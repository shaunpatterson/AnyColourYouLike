import AnyColourCore

/// One setting read from everything selected: the same everywhere, or not.
enum Shared<Value: Equatable>: Equatable {
    /// Nothing selected has the setting.
    case absent
    case one(Value)
    case mixed

    init(_ values: some Sequence<Value>) {
        var found: Value?
        for next in values {
            if let first = found, first != next {
                self = .mixed
                return
            }
            found = next
        }
        self = found.map(Self.one) ?? .absent
    }

    /// The common value. `nil` when there is none to show.
    var value: Value? {
        if case .one(let value) = self { value } else { nil }
    }
}

/// What the inspector shows for a selection.
struct SelectionValues {
    private(set) var textStyles: [TextStyle]
    private(set) var lists: Shared<TextLine.List>
    let shapes: [AnyColourCore.Shape]
    let lines: [Connector]
    /// Fill as `Editor.setColor` applies it: ink, lines, text and tables have one colour, which this is.
    let fill: Shared<RGBA?>
    let opacity: Shared<Double>

    init(_ items: [Item]) {
        let texts = items.compactMap(\.content.richText)
        let tables = items.compactMap { if case .table(let table) = $0.content { table.textStyle } else { nil } }
        textStyles = texts.flatMap { $0.styles(in: 0..<$0.length) } + tables
        lists = Shared(
            texts.flatMap { text in text.lines(in: 0..<text.length).compactMap { text.line($0).list } }
                + tables.map { TextLine.List($0.list) })
        shapes = items.compactMap { if case .shape(let v) = $0.content { v } else { nil } }
        lines = items.compactMap { if case .connector(let v) = $0.content { v } else { nil } }
        fill = Shared(items.flatMap(Self.fills))
        opacity = Shared(items.map { $0.meta.opacity ?? 1 })
    }

    /// While text is being typed, its styles are those of the words selected in it.
    init(_ controller: CanvasController) {
        self.init(controller.editor.selectedItems)
        guard let typing = controller.typing else { return }
        (textStyles, lists) = (typing.styles, Shared(typing.lists))
    }

    func text<Value>(_ read: (TextStyle) -> Value) -> Shared<Value> { Shared(textStyles.map(read)) }
    func shape<Value>(_ read: (AnyColourCore.Shape) -> Value) -> Shared<Value> { Shared(shapes.map(read)) }
    func line<Value>(_ read: (Connector) -> Value) -> Shared<Value> { Shared(lines.map(read)) }

    private static func fills(of item: Item) -> [RGBA?] {
        switch item.content {
        case .ink(let strokes): strokes.map(\.color)
        case .shape(let v): [v.fill]
        case .sticky(let v): [v.color]
        case .text(let v): [v.style.color]
        case .connector(let v): [v.color]
        case .table(let v): [v.lineColor]
        case .picture, .link, .file, .board: []
        }
    }
}
