import Foundation
import Observation

/// Every change to an open board goes through here, so that all of it can be undone.
@Observable
public final class Editor {
    public enum Alignment: CaseIterable, Sendable { case left, centerX, right, top, centerY, bottom }
    public enum Axis: CaseIterable, Sendable { case horizontal, vertical }

    private static let undoLimit = 200
    static let pasteOffset = Point(x: 24, y: 24)

    public private(set) var board: Board
    /// The board's title. Views that show no more than this are not updated for every change to an item.
    public private(set) var title: String
    public var selection: Set<UUID> = [] { didSet { selected = nil } }
    /// The layer new items are put on; `nil` is the base layer.
    public var activeLayer: UUID?
    private var undoStack: [EditStep] = []
    private var redoStack: [EditStep] = []
    /// Set while a drag is in progress so that the whole drag is one undo step.
    var transaction: Board?
    /// Read through `index`.
    @ObservationIgnored var storedIndex: BoardIndex
    /// Where the selected items are and the box around them, once asked for.
    @ObservationIgnored var selected: (positions: [Int], frame: Rect?)?
    @ObservationIgnored var damage = DamageLog()
    /// Read through `outline`.
    @ObservationIgnored var storedOutline: (revision: Int, outline: BoardOutline)?
    var clipboard: [Item] = []
    var styleClipboard: Item.Content?
    /// While set nothing done here changes the board, from whichever menu or key it comes. What others do still
    /// arrives.
    public internal(set) var isReadOnly = false
    /// Bumped on every change; observers use it to schedule saves.
    public internal(set) var revision = 0

    public init(board: Board) {
        (self.board, title) = (board, board.title)
        storedIndex = BoardIndex(board.items)
    }

    public var canUndo: Bool { !isReadOnly && !undoStack.isEmpty }
    public var canRedo: Bool { !isReadOnly && !redoStack.isEmpty }
    public var canPaste: Bool { !clipboard.isEmpty }

    public var selectedItems: [Item] { selectedPositions.map { board.items[$0] } }

    public var selectionFrame: Rect? { whereSelected.frame }

    public func item(_ id: UUID) -> Item? { index.position(of: id).map { board.items[$0] } }

    /// For `adopt`, which keeps the index in step.
    func replaceBoard(with next: Board) {
        // Assigning to `board` would first compare the two boards, which has just been done.
        withMutation(keyPath: \.board) { _board = next }
        if title != next.title { title = next.title }
    }

    // MARK: Undo

    public func change(_ body: (inout Board) -> Void) {
        if isReadOnly { return }
        let before = board
        let next = outcome(of: body)
        if adopt(next), transaction == nil { push(from: before, to: next) }
    }

    /// The board as a change would leave it, with all that follows from it.
    func outcome(of body: (inout Board) -> Void) -> Board {
        var next = board
        body(&next)
        ContainerLayout.carry(&next, since: board, index)
        NoteLayout.pin(&next, since: board, index)
        followUp(&next)
        if transaction == nil { ContainerLayout.join(&next, since: board, index) }
        return next
    }

    public func beginTransaction() {
        if transaction == nil { transaction = board }
    }

    /// Ends a transaction as if it had never begun.
    func rollBack() {
        guard let before = transaction else { return }
        transaction = nil
        adopt(before)
        forgetMissing()
    }

    public func endTransaction() {
        guard let before = transaction else { return }
        // What a drag moved joins or leaves a frame only when it is let go.
        if before != board { change { ContainerLayout.join(&$0, since: before, storedIndex) } }
        transaction = nil
        if before != board { push(from: before, to: board) }
    }

    /// Makes a change part of the undo step that put `id` on the board, if that was the last one.
    func extendInsertion(of id: UUID, _ body: (inout Board) -> Void) {
        func holds(_ board: Board) -> Bool { board.items.contains { $0.id == id } }
        guard transaction == nil, let step = undoStack.last, !holds(step.before.board), holds(step.after.board) else {
            change(body)
            return
        }
        undoStack.removeLast()
        transaction = taking(step.after.board, to: step.before.board)
        change(body)
        endTransaction()
    }

    private func push(from before: Board, to after: Board) {
        let start = BoardSnapshot(before, sharing: undoStack.last?.after)
        undoStack.append(EditStep(before: start, after: BoardSnapshot(after, sharing: start)))
        if undoStack.count > Self.undoLimit { undoStack.removeFirst() }
        redoStack = []
    }

    public func undo() {
        if isReadOnly { return }
        endTransaction()
        // A step that others have since overwritten changes nothing, so carry on to the one before.
        while let step = undoStack.popLast() {
            redoStack.append(step)
            if move(from: step.after.board, to: step.before.board) { break }
        }
    }

    public func redo() {
        if isReadOnly { return }
        endTransaction()
        while let step = redoStack.popLast() {
            undoStack.append(step)
            if move(from: step.before.board, to: step.after.board) { break }
        }
    }

    // MARK: Items

    @discardableResult
    public func insert(_ content: Item.Content, select: Bool = true) -> UUID {
        let item = Item(content: content, meta: ItemMeta(layer: activeLayer))
        change { $0.items.append(item) }
        if select, !isReadOnly { selection = [item.id] }
        return item.id
    }

    /// Adds a finished stroke. Consecutive strokes share one item, which keeps large boards fast.
    public func addStroke(_ stroke: Stroke, groupingLimit: Int = 32) {
        if let note = NoteFinder(board).note(for: stroke) {
            write(stroke, on: note, groupingLimit)
            return
        }
        change { board in
            if let last = board.items.last, !last.locked, last.group == nil, last.meta == home(for: stroke.bounds),
                case .ink(var strokes) = last.content,
                strokes.count < groupingLimit, last.frame.insetBy(-80).intersects(stroke.bounds)
            {
                strokes.append(stroke)
                board.items[board.items.count - 1].content = .ink(strokes)
            } else {
                board.items.append(Item(content: .ink([stroke]), meta: ItemMeta(layer: activeLayer)))
            }
        }
    }

    /// Removes whole strokes touching `p`.
    public func erase(at p: Point, radius: Double) {
        var kept: [(position: Int, strokes: [Stroke])] = []
        for i in index.positions(near: Rect(p, p).insetBy(-radius)) where board.isEditable(board.items[i]) {
            guard case .ink(let strokes) = board.items[i].content else { continue }
            let rest = strokes.filter { !$0.isHit(at: p, tolerance: radius) }
            if rest.count != strokes.count { kept.append((i, rest)) }
        }
        if kept.isEmpty { return }
        change { board in
            for (i, strokes) in kept.reversed() {
                if strokes.isEmpty { board.items.remove(at: i) } else { board.items[i].content = .ink(strokes) }
            }
        }
        forgetMissing()
    }

    /// Replaces the content of one item.
    public func update(_ id: UUID, _ body: (inout Item.Content) -> Void) {
        guard let i = index.position(of: id), board.isEditable(board.items[i]) else { return }
        change { body(&$0.items[i].content) }
    }

    func updateSelected(_ body: (inout Item) -> Void) {
        let positions = selectedPositions.filter { board.isEditable(board.items[$0]) }
        if positions.isEmpty { return }
        change { board in
            for i in positions { body(&board.items[i]) }
        }
    }

    public func setText(_ text: String, of id: UUID, cell: Int? = nil) {
        update(id) { content in
            switch content {
            case .shape(var v):
                v.text = v.container == true ? FrameTitle.tidied(text) : text
                content = .shape(v)
            case .sticky(var v):
                v.text = text
                content = .sticky(v)
            case .text(var v):
                v.text = text
                content = .text(v)
            case .table(var v):
                guard let cell, v.cells.indices.contains(cell) else { return }
                v.cells[cell] = text
                v.fitText()
                content = .table(v)
            case .link(var v):
                v.title = text
                content = .link(v)
            case .file(var v):
                v.name = text
                content = .file(v)
            case .board(var v):
                v.title = text
                content = .board(v)
            case .connector(var v):
                v.label = text.isEmpty ? nil : text
                content = .connector(v)
            case .ink, .picture: break
            }
        }
    }

    // MARK: Selection

    /// Selects the item and everything grouped with it.
    public func select(_ id: UUID, extending: Bool = false) {
        guard let item = item(id) else { return }
        let ids = item.group.map { group in board.items.filter { $0.group == group }.map(\.id) } ?? [id]
        if !extending {
            selection = Set(ids)
        } else if selection.contains(id) {
            selection.subtract(ids)
        } else {
            selection.formUnion(ids)
        }
    }

    public func select(in rect: Rect) {
        selectWithGroups(
            index.positions(near: rect).filter { i in
                // Something inside a frame can be boxed without taking the frame.
                board.items[i].isContainer ? rect.encloses(index.bounds[i]) : rect.intersects(index.bounds[i])
            })
    }

    /// Selects the editable ones among these, and everything grouped with them. Frames stand for what they hold.
    func selectWithGroups(_ positions: [Int]) {
        let items = positions.map { board.items[$0] }.filter(board.isEditable)
        let groups = Set(items.compactMap(\.group))
        var ids = Set(items.map(\.id))
        if !groups.isEmpty {
            for item in board.items where item.group.map(groups.contains) == true { ids.insert(item.id) }
        }
        ids.subtract(contentsOfHolders(among: ids))
        if ids != selection { selection = ids }
    }

    public func selectAll() {
        let all = Set(board.items.filter { board.isEditable($0) }.map(\.id))
        selection = all.subtracting(writing(on: all))
    }

    /// Front-most item under `p`.
    public func hit(_ p: Point, tolerance: Double) -> Item? {
        // A turned box reaches further along the axes than its tolerance.
        let near = index.positions(near: Rect(p, p).insetBy(-2 * tolerance))
        return near.last { i in
            board.isVisible(board.items[i]) && board.items[i].isHit(at: p, tolerance: tolerance)
        }
        .map { board.items[$0] }
    }
}
