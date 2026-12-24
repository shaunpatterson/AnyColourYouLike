import Foundation

/// What is made of words picked on a page of a PDF.
extension Editor {
    private static let highlightFill = RGBA(r: 1, g: 0.85, b: 0.1, a: 0.4)

    /// The highlights over any of these lines that may be changed.
    func highlights(on link: PassageLink) -> [UUID] {
        board.items.filter { item in
            guard case .shape = item.content, let own = item.meta.source, own.item == link.item, own.page == link.page,
                own.asset == link.asset, board.isEditable(item)
            else { return false }
            return own.lines.contains { line in link.lines.contains { $0.overlap(with: line) > 0 } }
        }
        .map(\.id)
    }

    /// Lays one shape over the lines, just in front of the page and behind whatever is written on it.
    ///
    /// The two are grouped, so that the highlight stays on its words. A locked page is left as it is, and goes nowhere.
    func highlight(_ link: PassageLink) {
        guard let page = item(link.item), let place = PagePlacement(page) else { return }
        let lines = link.lines.compactMap(place.visible)
        guard let first = lines.first else { return }
        let area = lines.dropFirst().reduce(first) { $0.union($1) }
        // Shapes turn about their own middle.
        let frame = area.offsetBy(place.turned(area.center) - area.center)
        var shape = Shape(kind: .custom, frame: frame, fill: Self.highlightFill, stroke: nil)
        shape.path = lines.flatMap { line -> [PathElement] in
            let corners = [Handle.topLeft, .topRight, .bottomRight, .bottomLeft].map { corner in
                area.map(corner.point(in: line), to: Rect(x: 0, y: 0, width: 1, height: 1))
            }
            return [.move(x: corners[0].x, y: corners[0].y)] + corners.dropFirst().map { .line(x: $0.x, y: $0.y) } + [
                .close
            ]
        }
        let isFree = board.isEditable(page)
        var mark = Item(content: .shape(shape), rotation: page.rotation)
        mark.group = page.group ?? (isFree && page.meta.cell == nil ? UUID() : nil)
        mark.meta = ItemMeta(layer: isFree ? page.meta.layer : activeLayer)
        (mark.meta.container, mark.meta.source) = (page.meta.container, link)
        change { board in
            guard let i = board.items.firstIndex(where: { $0.id == page.id }) else { return }
            if isFree { board.items[i].group = mark.group }
            board.items.insert(mark, at: i + 1)
        }
    }

    func removeHighlights(_ ids: [UUID]) {
        change { board in
            let groups = Set(board.items.filter { ids.contains($0.id) }.compactMap(\.group))
            board.items.removeAll { ids.contains($0.id) }
            // A group of one is none.
            for group in groups {
                let left = board.items.indices.filter { board.items[$0].group == group }
                if left.count == 1, board.isEditable(board.items[left[0]]) { board.items[left[0]].group = nil }
            }
        }
        forgetMissing()
    }

    /// Adds something with words from a page beside it, level with them, or after what is in the page's frame.
    func addNote(_ content: Item.Content, quoting link: PassageLink) -> UUID? {
        guard !isReadOnly, let page = item(link.item), let place = PagePlacement(page) else { return nil }
        let top = link.lines.compactMap(place.visible).map { place.bounds($0).minY }.min() ?? page.bounds.minY
        let frame = page.meta.container.flatMap { item($0) }.map(board.isEditable) == true ? page.meta.container : nil
        beginTransaction()
        let id = insert(content, inFrame: frame, from: Point(x: page.bounds.maxX + TidyLayout.gap, y: top))
        change { board in
            if let i = board.items.firstIndex(where: { $0.id == id }) { board.items[i].meta.source = link }
        }
        endTransaction()
        return id
    }
}
