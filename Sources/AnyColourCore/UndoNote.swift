import Foundation

/// Says for a moment what a tap has undone or redone.
public struct UndoNote: Equatable, Identifiable, Sendable {
    /// New each time, so that undoing twice shows twice.
    public let id = UUID()
    /// Such as "Undo Move Sticky Note".
    public let text: String
    /// Where the board changed, if it was in one or more items.
    public let area: Rect?

    /// `before` and `after` are the board either side of the undoing or redoing.
    init(from before: Board, to after: Board, redoing: Bool) {
        let edit = redoing ? BoardEdit(from: before, to: after) : BoardEdit(from: after, to: before)
        area = edit?.area
        if let edit {
            text = "\(redoing ? "Redo" : "Undo") \(edit.name)"
        } else {
            text = redoing ? "Nothing to Redo" : "Nothing to Undo"
        }
    }
}

/// An edit in a few words, worked out from the board either side of it.
struct BoardEdit {
    let name: String
    let area: Rect?

    init?(from before: Board, to after: Board) {
        let old = Dictionary(before.items.map { ($0.id, $0) }) { first, _ in first }
        let new = Set(after.items.map(\.id))
        let added = after.items.filter { old[$0.id] == nil }
        let removed = before.items.filter { !new.contains($0.id) }
        let changed = after.items.compactMap { item in
            old[item.id].flatMap { $0 == item ? nil : (before: $0, after: item) }
        }
        let touched = added + removed + changed.flatMap { [$0.before, $0.after] }
        let boxes = touched.map(\.bounds)
        area = boxes.first.map { boxes.dropFirst().reduce($0) { $0.union($1) } }
        if !added.isEmpty, removed.isEmpty {
            name = Self.isInk(added) ? "Drawing" : "Add \(Self.name(added))"
        } else if added.isEmpty, !removed.isEmpty {
            name = "Delete \(Self.name(removed))"
        } else if !added.isEmpty {
            name = "Change to \(Self.count(added.count + removed.count))"
        } else if !changed.isEmpty {
            name = Self.name(changed)
        } else if before != after {
            name = "Change to Board"
        } else {
            return nil
        }
    }

    private static func name(_ changes: [(before: Item, after: Item)]) -> String {
        let items = changes.map(\.after)
        if isInk(items) {
            let growth = changes.reduce(0) { $0 + strokes($1.after) - strokes($1.before) }
            if growth != 0 { return growth > 0 ? "Drawing" : "Erase" }
        }
        let moved = changes.filter { change in
            let (from, to) = (change.before.frame, change.after.frame)
            return from.x != to.x || from.y != to.y
        }
        // A line that follows what it is attached to changes shape, but it is the item that was moved.
        let carried = moved.filter { if case .connector = $0.after.content { false } else { true } }
        let leaders = carried.isEmpty ? moved : carried
        let isMove = !leaders.isEmpty && leaders.allSatisfy { isSameSize($0.before.frame, $0.after.frame) }
        return isMove ? "Move \(name(leaders.map(\.after)))" : "Change \(name(items))"
    }

    private static func isSameSize(_ a: Rect, _ b: Rect) -> Bool {
        abs(a.width - b.width) < 0.01 && abs(a.height - b.height) < 0.01
    }

    private static func isInk(_ items: [Item]) -> Bool {
        items.allSatisfy { if case .ink = $0.content { true } else { false } }
    }

    private static func strokes(_ item: Item) -> Int {
        if case .ink(let strokes) = item.content { strokes.count } else { 0 }
    }

    private static func count(_ number: Int) -> String { number == 1 ? "1 Item" : "\(number) Items" }

    private static func name(_ items: [Item]) -> String {
        if items.count == 1 { return name(items[0].content) }
        // A frame or table takes along what it holds, but it is the frame that was moved, copied or deleted.
        let all = Set(items.map(\.id))
        let free = items.filter { item in !(item.holder.map(all.contains) ?? false) }
        return free.count == 1 ? name(free[0].content) : count(items.count)
    }

    private static func name(_ content: Item.Content) -> String {
        switch content {
        case .ink: "Drawing"
        case .shape(let shape): shape.container == true ? "Frame" : shape.graph == nil ? "Shape" : "Graph"
        case .sticky: "Sticky Note"
        case .text: "Text"
        case .picture: "Picture"
        case .connector: "Line"
        case .table: "Table"
        case .link: "Link"
        case .file: "File"
        case .board: "Board Link"
        }
    }
}
