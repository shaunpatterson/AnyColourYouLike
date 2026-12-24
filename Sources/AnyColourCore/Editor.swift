import Foundation
import Observation

/// Every change to an open board goes through here, so that all of it can be undone.
@Observable
public final class Editor {
    public enum Alignment: CaseIterable, Sendable { case left, centerX, right, top, centerY, bottom }
    public enum Axis: CaseIterable, Sendable { case horizontal, vertical }

    private static let undoLimit = 200
    static let pasteOffset = Point(x: 24, y: 24)

    public internal(set) var board: Board
    public var selection: Set<UUID> = []
    /// The layer new items are put on; `nil` is the base layer.
    public var activeLayer: UUID?
    private var undoStack: [EditStep] = []
    private var redoStack: [EditStep] = []
    /// Set while a drag is in progress so that the whole drag is one undo step.
    var transaction: Board?
    var clipboard: [Item] = []
    var styleClipboard: Item.Content?
    /// Bumped on every change; observers use it to schedule saves.
    public internal(set) var revision = 0

    public init(board: Board) {
        self.board = board
    }

    public var canUndo: Bool { !undoStack.isEmpty }
    public var canRedo: Bool { !redoStack.isEmpty }
    public var canPaste: Bool { !clipboard.isEmpty }

    public var selectedItems: [Item] { board.items.filter { selection.contains($0.id) } }

    public var selectionFrame: Rect? {
        let items = selectedItems
        guard let first = items.first else { return nil }
        return items.dropFirst().reduce(first.bounds) { $0.union($1.bounds) }
    }

    public func item(_ id: UUID) -> Item? { board.items.first { $0.id == id } }

    // MARK: Undo

    public func change(_ body: (inout Board) -> Void) {
        var next = board
        body(&next)
        ContainerLayout.carry(&next, since: board)
        Self.reattach(&next)
        if transaction == nil { ContainerLayout.join(&next, since: board) }
        guard next != board else { return }
        if transaction == nil { push(EditStep(before: board, after: next)) }
        board = next
        revision += 1
    }

    public func beginTransaction() {
        if transaction == nil { transaction = board }
    }

    public func endTransaction() {
        guard let before = transaction else { return }
        // What a drag moved joins or leaves a frame only when it is let go.
        if before != board { change { ContainerLayout.join(&$0, since: before) } }
        transaction = nil
        if before != board { push(EditStep(before: before, after: board)) }
    }

    /// Makes a change part of the undo step that put `id` on the board, if that was the last one.
    func extendInsertion(of id: UUID, _ body: (inout Board) -> Void) {
        func holds(_ board: Board) -> Bool { board.items.contains { $0.id == id } }
        guard transaction == nil, let step = undoStack.last, !holds(step.before), holds(step.after) else {
            change(body)
            return
        }
        undoStack.removeLast()
        // Not `step.before`: other people may have changed the board since.
        var before = board
        before.items.removeAll { $0.id == id }
        transaction = before
        change(body)
        endTransaction()
    }

    private func push(_ step: EditStep) {
        undoStack.append(step)
        if undoStack.count > Self.undoLimit { undoStack.removeFirst() }
        redoStack = []
    }

    public func undo() {
        endTransaction()
        // A step that others have since overwritten changes nothing, so carry on to the one before.
        while let step = undoStack.popLast() {
            redoStack.append(step)
            if move(from: step.after, to: step.before) { break }
        }
    }

    public func redo() {
        while let step = redoStack.popLast() {
            undoStack.append(step)
            if move(from: step.before, to: step.after) { break }
        }
    }

    // MARK: Items

    @discardableResult
    public func insert(_ content: Item.Content, select: Bool = true) -> UUID {
        let item = Item(content: content, meta: ItemMeta(layer: activeLayer))
        change { $0.items.append(item) }
        if select { selection = [item.id] }
        return item.id
    }

    /// Adds a finished stroke. Consecutive strokes share one item, which keeps large boards fast.
    public func addStroke(_ stroke: Stroke, groupingLimit: Int = 32) {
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
        change { board in
            board.items = board.items.compactMap { item in
                guard board.isEditable(item), case .ink(let strokes) = item.content else { return item }
                let kept = strokes.filter { !$0.isHit(at: p, tolerance: radius) }
                if kept.count == strokes.count { return item }
                var next = item
                next.content = .ink(kept)
                return kept.isEmpty ? nil : next
            }
        }
        selection.formIntersection(board.items.map(\.id))
    }

    /// Replaces the content of one item.
    public func update(_ id: UUID, _ body: (inout Item.Content) -> Void) {
        change { board in
            guard let i = board.items.firstIndex(where: { $0.id == id }), board.isEditable(board.items[i]) else {
                return
            }
            body(&board.items[i].content)
        }
    }

    func updateSelected(_ body: (inout Item) -> Void) {
        change { board in
            for i in board.items.indices where selection.contains(board.items[i].id) && board.isEditable(board.items[i])
            {
                body(&board.items[i])
            }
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
        selection = []
        let inside = board.items.filter { item in
            board.isEditable(item) && (item.isContainer ? rect.encloses(item.frame) : rect.intersects(item.bounds))
        }
        for item in inside where !selection.contains(item.id) { select(item.id, extending: true) }
        deselectContents()
    }

    public func selectAll() { selection = Set(board.items.filter { board.isEditable($0) }.map(\.id)) }

    /// Front-most item under `p`.
    public func hit(_ p: Point, tolerance: Double) -> Item? {
        board.visibleItems.last { $0.isHit(at: p, tolerance: tolerance) }
    }
}
