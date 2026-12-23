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
        Self.reattach(&next)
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
        transaction = nil
        if before != board { push(EditStep(before: before, after: board)) }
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

    /// Keeps attached connector ends on the edge of what they point at.
    static func reattach(_ board: inout Board) {
        var frames: [UUID: Rect]?
        for i in board.items.indices {
            guard case .connector(var c) = board.items[i].content, c.start.item != nil || c.end.item != nil
            else { continue }
            let lookup =
                frames ?? Dictionary(board.items.map { ($0.id, $0.bounds) }) { first, _ in first }
            frames = lookup
            let startFrame = c.start.item.flatMap { lookup[$0] }
            let endFrame = c.end.item.flatMap { lookup[$0] }
            if c.start.item != nil, startFrame == nil { c.start.item = nil }
            if c.end.item != nil, endFrame == nil { c.end.item = nil }
            let startTarget = endFrame?.center ?? c.end.point
            let endTarget = startFrame?.center ?? c.start.point
            if let startFrame { c.start.point = edge(of: startFrame, toward: startTarget) }
            if let endFrame { c.end.point = edge(of: endFrame, toward: endTarget) }
            board.items[i].content = .connector(c)
        }
    }

    private static func edge(of rect: Rect, toward target: Point) -> Point {
        let d = target - rect.center
        guard d != .zero else { return rect.center }
        let scale = min(
            d.x == 0 ? .infinity : rect.width / 2 / abs(d.x),
            d.y == 0 ? .infinity : rect.height / 2 / abs(d.y))
        return Point(x: rect.midX + d.x * scale, y: rect.midY + d.y * scale)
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
            if let last = board.items.last, !last.locked, last.group == nil, last.meta == ItemMeta(layer: activeLayer),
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
                v.text = text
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
        let inside = board.items.filter { board.isEditable($0) && rect.intersects($0.bounds) }
        for item in inside where !selection.contains(item.id) { select(item.id, extending: true) }
    }

    /// Selects what a freehand loop surrounds: the items whose centre is inside it.
    public func select(inside loop: [Point]) {
        selection = []
        guard loop.count > 2 else { return }
        let inside = board.items.filter { board.isEditable($0) && $0.bounds.center.isInside(loop) }
        for item in inside where !selection.contains(item.id) { select(item.id, extending: true) }
    }

    public func selectAll() { selection = Set(board.items.filter { board.isEditable($0) }.map(\.id)) }

    /// Front-most item under `p`.
    public func hit(_ p: Point, tolerance: Double) -> Item? {
        board.visibleItems.last { $0.isHit(at: p, tolerance: tolerance) }
    }
}
