import Foundation

/// The items of a new board that only show what the rest is for, as they were when it was made.
public struct Examples: Sendable {
    private var items: [Item]
    /// Whether `items` are those that were cleared away, which undo may bring back.
    private var areCleared = false

    public init(_ ids: Set<UUID>, on board: Board) { items = board.items.filter { ids.contains($0.id) } }

    /// Whether any is still as it was. Asked at every step of a drag, so it looks at nothing else on the board.
    func areLeft(on editor: Editor) -> Bool {
        // A line alone is nothing to ask about, unless it was cleared.
        items.contains { (areCleared || !$0.isConnector) && isUntouched($0, on: editor) }
    }

    /// Those to clear away: neither changed since, nor in use by something of the person's own.
    func unused(on editor: Editor) -> Set<UUID> {
        let untouched = items.filter { isUntouched($0, on: editor) }
        let known = Set(untouched.map(\.id))
        let used = Set(editor.board.items.filter { !known.contains($0.id) }.flatMap(\.uses))
        let going = Set(untouched.filter { !$0.isConnector && !used.contains($0.id) }.map(\.id))
        let staying = Set(items.map(\.id)).subtracting(going)
        // A line stays with an example that stays, as long as it still leads somewhere.
        let lines = untouched.filter { line in
            line.isConnector
                && (line.joined.contains { going.contains($0) || editor.item($0) == nil }
                    || !line.joined.contains(where: staying.contains))
        }
        return going.union(lines.map(\.id))
    }

    mutating func keepOnly(cleared ids: Set<UUID>) {
        items.removeAll { !ids.contains($0.id) }
        areCleared = true
    }

    private func isUntouched(_ item: Item, on editor: Editor) -> Bool {
        guard var now = editor.item(item.id) else { return false }
        if case .connector(let line) = item.content, case .connector(var next) = now.content {
            // Its ends follow what they are joined to, and come loose when that is deleted.
            for end in [\Connector.start, \Connector.end] {
                guard let id = line[keyPath: end].item else { continue }
                if next[keyPath: end].item == id || (next[keyPath: end].item == nil && editor.item(id) == nil) {
                    next[keyPath: end] = line[keyPath: end]
                }
            }
            now.content = .connector(next)
        }
        return now == item
    }
}

extension Item {
    /// What a line is joined to.
    var joined: [UUID] {
        guard case .connector(let line) = content else { return [] }
        return [line.start.item, line.end.item].compactMap(\.self)
    }

    /// What it would come loose from: that, and what it is in or written on.
    var uses: [UUID] { joined + [meta.container, meta.cell?.table].compactMap(\.self) }
}

public extension CanvasController {
    /// Whether to ask what should become of the examples.
    var offersToClearExamples: Bool { !isReading && examples?.areLeft(on: editor) == true }

    /// Takes the examples away that nobody has touched, as one undo step. Undoing it brings the question back too.
    func clearExamples() {
        // What is being typed counts.
        editingItem = nil
        guard !isReading, let going = examples?.unused(on: editor) else { return }
        editor.change { board in board.items.removeAll { going.contains($0.id) } }
        editor.forgetMissing()
        examples?.keepOnly(cleared: going)
    }
}
