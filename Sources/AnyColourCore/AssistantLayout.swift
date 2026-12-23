import Foundation

private enum Metrics {
    static let gap = 24.0
    static let sticky = 200.0
    static let summaryWidth = 320.0
    static let node = (width: 200.0, height: 64.0)
    static let column = 220.0
}

/// Putting the assistant's answers on the board. Each call is one undo step, and nothing new covers anything.
public extension Editor {
    /// Items whose text the assistant may summarise, top to bottom then left to right.
    var assistantBoardTexts: [String] { Self.readingOrder(board.visibleItems).map(\.text).filter { !$0.isEmpty } }

    /// The selected notes, text boxes and shapes that have text, in reading order.
    var assistantNotes: [Item] {
        Self.readingOrder(
            selectedItems.filter { item in
                switch item.content {
                case .sticky, .shape, .text: !item.text.isEmpty
                default: false
                }
            })
    }

    /// A grid of sticky notes around `centre`. Returns the area it covers, or `nil` for no ideas.
    @discardableResult
    func addStickies(_ ideas: [String], centredOn centre: Point, styles: InsertStyles = InsertStyles()) -> Rect? {
        let columns = min(4, Int(Double(ideas.count).squareRoot().rounded(.up)))
        let step = Metrics.sticky + Metrics.gap
        let items = ideas.enumerated().map { index, idea in
            var note = styles.sticky(
                frame: Rect(
                    x: Double(index % columns) * step, y: Double(index / columns) * step,
                    width: Metrics.sticky, height: Metrics.sticky))
            note.text = idea
            return Item(content: .sticky(note))
        }
        return place(items, centredOn: centre)
    }

    /// One note holding the summary as bullet points.
    @discardableResult
    func addSummary(_ points: [String], centredOn centre: Point, styles: InsertStyles = InsertStyles()) -> Rect? {
        guard !points.isEmpty else { return nil }
        // Roughly 36 characters fit on a line of this note.
        let lines = points.reduce(0) { $0 + max(1, ($1.count + 35) / 36) }
        let height = max(Metrics.sticky, Double(lines) * 20 + 24)
        var note = styles.sticky(frame: Rect(x: 0, y: 0, width: Metrics.summaryWidth, height: height))
        note.text = points.joined(separator: "\n")
        (note.textStyle.size, note.textStyle.list, note.textStyle.alignment) = (15, .bullet, .leading)
        return place([Item(content: .sticky(note))], centredOn: centre)
    }

    /// A table with a heading row and one row for each task.
    @discardableResult
    func addTaskTable(_ tasks: [AssistantTask], centredOn centre: Point) -> Rect? {
        guard !tasks.isEmpty else { return nil }
        // Roughly 28 characters fit on a line of a cell.
        let longest = tasks.map(\.task.count).max() ?? 0
        let rowHeight = max(44, Double((longest + 27) / 28) * 18 + 16)
        let rows = tasks.count + 1
        var table = Table(
            frame: Rect(x: 0, y: 0, width: 3 * Metrics.column, height: Double(rows) * rowHeight),
            rows: rows, columns: 3, textStyle: TextStyle(size: 14))
        let cells = [["Task", "Owner", "Due"]] + tasks.map { [$0.task, $0.owner, $0.due] }
        table.cells = cells.flatMap(\.self)
        return place([Item(content: .table(table))], centredOn: centre)
    }

    /// An ordinary mind map, so that adding children and tidying work on it afterwards.
    @discardableResult
    func addMindMap(_ outline: AssistantOutline, centredOn centre: Point) -> Rect? {
        var nodes: [Item] = []
        var links: [Item] = []
        func node(_ text: String, under parent: Item?, fill: RGBA) -> Item {
            // Initial positions only fix the order; tidying moves everything but the root.
            let frame = Rect(
                x: 0, y: Double(nodes.count) * 100, width: Metrics.node.width, height: Metrics.node.height)
            let shape = Shape(
                kind: .roundedRectangle, frame: frame, fill: fill, text: text,
                textStyle: TextStyle(size: 15, alignment: .center))
            let item = Item(content: .shape(shape))
            nodes.append(item)
            if let parent {
                let link = Connector(
                    start: Connector.End(item: parent.id, point: parent.bounds.center),
                    end: Connector.End(item: item.id, point: frame.center), route: .curved, color: .gray)
                links.append(Item(content: .connector(link)))
            }
            return item
        }
        let root = node(outline.topic, under: nil, fill: .yellow)
        for branch in outline.branches {
            let parent = node(branch.title, under: root, fill: RGBA(r: 0.84, g: 0.91, b: 1))
            for point in branch.points { _ = node(point, under: parent, fill: RGBA(r: 0.93, g: 0.95, b: 0.97)) }
        }
        let scratch = Editor(board: Board(title: "", items: links + nodes))
        scratch.tidyMindMap(from: root.id)
        return place(scratch.board.items, centredOn: centre)
    }

    /// Applies rewrites as one step, skipping any item that was edited, locked or removed meanwhile.
    /// Returns whether anything changed.
    @discardableResult
    func apply(_ rewrites: [Assistant.Rewrite]) -> Bool {
        endTransaction()
        let before = revision
        beginTransaction()
        for rewrite in rewrites where item(rewrite.id)?.text == rewrite.old {
            setText(rewrite.new, of: rewrite.id)
        }
        endTransaction()
        return revision != before
    }
}

private extension Editor {
    static func readingOrder(_ items: [Item]) -> [Item] {
        items.map { ($0, $0.bounds) }.sorted { ($0.1.minY, $0.1.minX) < ($1.1.minY, $1.1.minX) }.map(\.0)
    }

    /// Moves `items`, which do not overlap each other, to clear space at or below `centre`, adds and selects them.
    func place(_ items: [Item], centredOn centre: Point) -> Rect? {
        let boxes = items.filter { !$0.isConnector }.map(\.bounds)
        guard let first = boxes.first else { return nil }
        let block = boxes.dropFirst().reduce(first) { $0.union($1) }
        var spot = Rect(
            x: centre.x - block.width / 2, y: centre.y - block.height / 2, width: block.width, height: block.height)
        let obstacles = board.visibleItems.filter { !$0.isConnector }.map(\.bounds).sorted { $0.minY < $1.minY }
        // Top to bottom, so moving below one obstacle never lands on an earlier one.
        for other in obstacles where spot.insetBy(-Metrics.gap / 2).intersects(other) {
            spot.y = other.maxY + Metrics.gap
        }
        let shift = Point(x: spot.x - block.x, y: spot.y - block.y)
        let added = items.map { item in
            var next = item
            next.frame = item.frame.offsetBy(shift)
            next.meta.layer = activeLayer
            return next
        }
        // Not merged into a drag or a text edit that happens to be open.
        endTransaction()
        change { $0.items += added }
        selection = Set(added.map(\.id))
        return spot
    }
}

private extension Item {
    var isConnector: Bool {
        if case .connector = content { true } else { false }
    }
}
