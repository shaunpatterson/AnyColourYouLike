import Foundation

extension Editor {
    // MARK: Clipboard

    public func copy() {
        if !selection.isEmpty { clipboard = selectedWithContents }
    }

    public func cut() {
        copy()
        delete()
    }

    public func paste() {
        let copies = Self.clones(of: clipboard, offset: Self.pasteOffset)
        guard !copies.isEmpty else { return }
        add(copies)
        clipboard = copies
    }

    public func duplicate() { add(Self.clones(of: selectedWithContents, offset: Self.pasteOffset)) }

    /// Adds what a shape of the person's own is made of, with `centre` in the middle of it.
    public func insert(_ contents: ShapeContents, around centre: Point) {
        guard !isReadOnly, let area = contents.area else { return }
        var copies = Self.clones(of: contents.items, offset: centre - area.center)
        for i in copies.indices { copies[i].meta.layer = activeLayer }
        add(copies)
    }

    /// Adds copies as one undo step, and selects them.
    private func add(_ copies: [Item]) {
        guard !copies.isEmpty else { return }
        change { $0.items.append(contentsOf: copies) }
        selection = Set(copies.map(\.id))
        deselectContents()
    }

    /// A frame is copied with what it holds, and a table with what its cells hold.
    public var selectedWithContents: [Item] {
        let ids = selectionWithContents
        return board.items.filter { ids.contains($0.id) }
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
            next.meta.cell = item.meta.cell.flatMap { cell in
                ids[cell.table].map { CellAnchor(table: $0, row: cell.row, column: cell.column) }
            }
            // A copy made without its frame or note lands in the one it is dropped on.
            next.meta.container = item.meta.container.flatMap { ids[$0] ?? (item.isInk ? nil : $0) }
            // A note copied with the page it quotes goes with that copy, and alone still quotes the same page.
            if let page = item.meta.source.flatMap({ ids[$0.item] }) { next.meta.source?.item = page }
            next.frame = next.frame.offsetBy(offset)
            return next
        }
    }
}
