import Foundation

/// Collects a template's items, laid out from a top left corner at zero.
struct TemplateBuilder {
    /// Colours light enough for black text.
    enum Tint {
        static let gray = RGBA(r: 0.95, g: 0.95, b: 0.96)
        static let blue = RGBA(r: 0.84, g: 0.91, b: 1)
        static let green = RGBA(r: 0.85, g: 0.95, b: 0.85)
        static let yellow = RGBA(r: 1, g: 0.95, b: 0.75)
        static let red = RGBA(r: 1, g: 0.87, b: 0.85)
        static let purple = RGBA(r: 0.93, g: 0.87, b: 0.99)
    }

    /// For text over a tint. Black text turns white in Dark Mode, but what is filled stays as it is.
    static let ink = RGBA(r: 0.22, g: 0.22, b: 0.24)

    static let weekdays = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]

    private(set) var items: [Item] = []
    /// Those that only show what the rest is for.
    private(set) var examples: Set<UUID> = []
    private var sections: [BoardScene] = []

    @discardableResult
    private mutating func add(_ content: Item.Content) -> UUID {
        let item = Item(content: content)
        items.append(item)
        return item.id
    }

    /// Everything `add` adds is an example, and can be cleared away.
    mutating func example(_ add: (inout Self) -> Void) {
        let first = items.count
        add(&self)
        examples.formUnion(items[first...].map(\.id))
    }

    /// A filled shape with centred text.
    @discardableResult
    mutating func shape(_ kind: Shape.Kind, _ frame: Rect, _ text: String, fill: RGBA) -> UUID {
        add(.shape(Shape(kind: kind, frame: frame, fill: fill, text: text, textStyle: TextStyle(alignment: .center))))
    }

    /// An empty box with a grey edge.
    mutating func outline(_ frame: Rect) {
        add(.shape(Shape(kind: .rectangle, frame: frame, fill: nil, stroke: .gray)))
    }

    @discardableResult
    mutating func sticky(_ frame: Rect, _ text: String, color: RGBA) -> UUID {
        add(.sticky(Sticky(frame: frame, text: text, color: color)))
    }

    mutating func text(_ frame: Rect, _ text: String, style: TextStyle) {
        add(.text(TextBox(frame: frame, text: text, style: style)))
    }

    /// A bold, centred line of text.
    mutating func heading(_ frame: Rect, _ text: String, size: Double) {
        heading(frame, text, size: size, color: .black)
    }

    mutating func heading(_ frame: Rect, _ text: String, size: Double, color: RGBA) {
        self.text(frame, text, style: TextStyle(size: size, bold: true, alignment: .center, color: color))
    }

    /// A table filled row by row; the column count is that of the first row.
    mutating func table(_ frame: Rect, _ rows: [[String]]) {
        var table = Table(frame: frame, rows: rows.count, columns: rows.first?.count ?? 0)
        table.cells = rows.flatMap(\.self)
        add(.table(table))
    }

    /// A straight arrow from one item to another.
    mutating func arrow(_ start: UUID, _ end: UUID, label: String?) {
        connect(start, end, route: .straight, head: true, label: label)
    }

    /// A curved line without a head.
    mutating func branch(_ start: UUID, _ end: UUID) {
        connect(start, end, route: .curved, head: false, label: nil)
    }

    private mutating func connect(_ start: UUID, _ end: UUID, route: Connector.Route, head: Bool, label: String?) {
        var connector = Connector(
            start: Connector.End(item: start, point: .zero),
            end: Connector.End(item: end, point: .zero, arrow: head), route: route)
        connector.label = label
        add(.connector(connector))
    }

    /// A knowledge map from its text. What is `kept` is no example.
    mutating func map(_ text: String, theme: MapTheme, kept: String) {
        let made = MapDraft().result(KnowledgeText(text), theme: theme, biggerHubs: false)
        items += made.lines + made.nodes
        examples.formUnion((made.lines + made.nodes).filter { $0.text != kept }.map(\.id))
    }

    /// A dashed divider attached to nothing.
    mutating func divider(from start: Point, to end: Point, label: String) {
        var connector = Connector(
            start: Connector.End(point: start), end: Connector.End(point: end), color: .gray)
        (connector.dash, connector.label) = (.dashed, label)
        add(.connector(connector))
    }

    /// A sequence diagram, which opens in its builder.
    mutating func diagram(_ diagram: SequenceDiagram) { items += diagram.items() }

    /// Records a part of the template worth jumping to.
    mutating func section(_ name: String, _ frame: Rect) {
        sections.append(BoardScene(name: name, rect: frame))
    }

    /// Moves everything to `origin` and draws attached connectors up to the edges of their items.
    mutating func place(at origin: Point) {
        for i in items.indices { items[i].frame = items[i].frame.offsetBy(origin) }
        for i in sections.indices { sections[i].rect = sections[i].rect.offsetBy(origin) }
        // Any change to a board reattaches its connectors.
        let editor = Editor(board: Board(title: "", items: items))
        editor.change { _ in }
        items = editor.board.items
    }

    func scenes(named name: String) -> [BoardScene] {
        guard let first = items.first else { return sections }
        let all = items.dropFirst().reduce(first.bounds) { $0.union($1.bounds) }
        return [BoardScene(name: name, rect: all.insetBy(-40))] + sections
    }
}
