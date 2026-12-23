import Foundation

extension Editor {
    // MARK: Clipboard

    public func copy() {
        if !selection.isEmpty { clipboard = selectedItems }
    }

    public func cut() {
        copy()
        delete()
    }

    public func paste() {
        let copies = Self.clones(of: clipboard, offset: Self.pasteOffset)
        guard !copies.isEmpty else { return }
        change { $0.items.append(contentsOf: copies) }
        selection = Set(copies.map(\.id))
        clipboard = copies
    }

    public func duplicate() {
        let copies = Self.clones(of: selectedItems, offset: Self.pasteOffset)
        guard !copies.isEmpty else { return }
        change { $0.items.append(contentsOf: copies) }
        selection = Set(copies.map(\.id))
    }

    /// Copies with fresh identities; groups and connections among the copies are preserved.
    private static func clones(of items: [Item], offset: Point) -> [Item] {
        let ids = Dictionary(items.map { ($0.id, UUID()) }) { first, _ in first }
        var groups: [UUID: UUID] = [:]
        return items.map { item in
            var next = Item(
                id: ids[item.id] ?? UUID(), content: item.content, rotation: item.rotation, meta: item.meta)
            if let group = item.group {
                let mapped = groups[group] ?? UUID()
                groups[group] = mapped
                next.group = mapped
            }
            if case .connector(var c) = next.content {
                c.start.item = c.start.item.flatMap { ids[$0] }
                c.end.item = c.end.item.flatMap { ids[$0] }
                next.content = .connector(c)
            }
            next.frame = next.frame.offsetBy(offset)
            return next
        }
    }
}
