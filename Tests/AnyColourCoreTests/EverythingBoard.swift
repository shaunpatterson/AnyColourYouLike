import Foundation

@testable import AnyColourCore

/// A board that uses every field anything on a board can have.
struct EverythingBoard {
    private(set) var board = Board(title: "Everything", background: RGBA(r: 0.9, g: 0.95, b: 1), showsGrid: false)

    init(linkingTo other: UUID, image: String, pdf: String, file: String) {
        let (layer, group) = (Layer(name: "Notes", hidden: false, locked: true), UUID())
        board.layers = [layer, Layer(name: "Hidden", hidden: true)]
        board.scenes = [BoardScene(name: "Start", rect: Rect(x: 0, y: 0, width: 640, height: 480))]
        (board.paper, board.appearance) = (.isometric, .dark)
        board.scale = BoardScale(unit: .feet, ratio: 48)

        let frame = Item(content: .shape(Self.paper))
        let table = Item(content: .table(Self.cells))
        var page = Picture(frame: Self.box(4), asset: pdf, crop: Rect(x: 0.125, y: 0, width: 0.8, height: 0.9), page: 1)
        (page.flipHorizontal, page.flipVertical, page.mask) = (true, false, .ellipse)
        page.scale = PictureScale(width: 1_250.5, height: 900, unit: .miles, bar: .topRight)
        let picture = Item(content: .picture(page), rotation: 0.5)
        var note = Item(content: .sticky(Self.sticky), locked: true, group: group)
        note.meta = ItemMeta(
            opacity: 0.5, link: "https://example.com", layer: layer.id, votes: 3, comment: "Why not?")
        note.meta.container = frame.id
        note.meta.source = PassageLink(
            item: picture.id, asset: pdf, page: 1, lines: [Rect(x: 0.1, y: 0.2, width: 0.3, height: 0.05)])
        var cover = Item(content: .shape(Self.outline), group: group)
        var graph = Shape(kind: .rectangle, frame: Self.box(9), text: "y = sin x")
        graph.graph = Graph(x: GraphSpan(-3, 3), y: GraphSpan(-1, 1), colors: [.red])
        cover.meta.cover = true
        cover.meta.mapPart = MapPart(.midnight, NodeKind.main)
        cover.meta.part = SequencePart(key: "0.note", place: Self.box(1), about: "Note about A")
        var cell = Item(content: .text(Self.textBox))
        cell.meta.cell = CellAnchor(table: table.id, row: 1, column: 0)
        var writing = Item(content: .ink([Self.stroke]))
        writing.meta.container = note.id
        board.items = [
            frame, table, picture, note, cover, cell, Item(content: .shape(graph)), writing,
            Item(content: .connector(Self.line(from: note.id, to: table.id))),
            Self.smaller(Picture(frame: Self.box(5), asset: image)),
            Item(content: .link(LinkCard(frame: Self.box(6), url: "https://example.com/a", title: "A page"))),
            Item(content: .file(FileCard(frame: Self.box(7), asset: file, name: "notes.txt"))),
            Item(content: .board(BoardCard(frame: Self.box(8), board: other, title: "Other"))),
        ]
        // As it is after any change: cells as large as what is in them, and lines that end where things are.
        Editor.followUp(&board, from: BoardIndex([]))
    }

    private static func box(_ place: Double) -> Rect { Rect(x: place * 300, y: 40, width: 220, height: 160) }

    private static let looks: TextStyle = {
        var style = TextStyle(
            size: 21, bold: true, italic: true, alignment: .trailing, list: .numbered, color: .blue, font: "Georgia",
            underline: true)
        (style.strikethrough, style.highlight) = (false, .yellow)
        return style
    }()

    private static let formatting: TextFormatting = {
        var format = TextFormat(link: "https://example.com/words")
        (format.size, format.bold, format.italic, format.underline) = (30, true, false, true)
        (format.strikethrough, format.color, format.highlight, format.font) = (true, .red, .yellow, "Menlo")
        let due = DueDate(year: 2_031, month: 2, day: 28, minute: 570)
        return TextFormatting(
            runs: [TextRun(start: 0, length: 4, format: format)],
            lines: [TextLine(list: .checklist, indent: 1, checked: true, due: due), TextLine(list: .bullet)])
    }()

    private static let outline: Shape = {
        var shape = Shape(
            kind: .custom, frame: box(1), fill: .green, stroke: .black, lineWidth: 3, text: "Some words\nmore",
            textStyle: looks,
            path: [
                .move(x: 0, y: 0), .line(x: 1, y: 0), .quad(cx: 1, cy: 1, x: 0.5, y: 1),
                .cubic(c1x: 0.4, c1y: 0.9, c2x: 0.2, c2y: 0.5, x: 0, y: 0.5), .close,
            ])
        (shape.dash, shape.shadow, shape.flipHorizontal, shape.flipVertical) = (.dashed, true, true, true)
        shape.formatting = formatting
        return shape
    }()

    private static let paper: Shape = {
        var shape = Shape(kind: .rectangle, frame: Rect(x: -40, y: -40, width: 595, height: 842), text: "Page")
        (shape.container, shape.ruling) = (true, .cornell)
        shape.sequence = SequenceSource(SequenceDiagram("sequenceDiagram\nA->>B: Hi") ?? SequenceDiagram(), .ocean)
        return shape
    }()

    private static let sticky: Sticky = {
        var note = Sticky(frame: box(0), text: "Some words\nmore", color: .orange, textStyle: looks)
        note.formatting = formatting
        return note
    }()

    private static let textBox: TextBox = {
        var text = TextBox(frame: box(2), text: "Some words\nmore", style: looks)
        text.formatting = formatting
        return text
    }()

    private static let cells: Table = {
        var table = Table(frame: box(3), rows: 2, columns: 2, textStyle: looks, lineColor: .red)
        (table.cells, table.header) = (["a", "b", "c", "d"], true)
        (table.columnWidths, table.rowHeights) = ([1, 3], [2, 1])
        table.cellStyles = [CellStyle(fill: .orange, text: looks)] + [CellStyle](repeating: CellStyle(), count: 3)
        return table
    }()

    private static func smaller(_ picture: Picture) -> Item {
        var item = Item(content: .picture(picture))
        item.meta.smaller = SmallerCopy(asset: picture.asset, original: String(repeating: "a", count: 64))
        return item
    }

    private static func line(from: UUID, to: UUID) -> Connector {
        var line = Connector(
            start: .init(item: from, point: Point(x: 220, y: 120), arrow: true),
            end: .init(item: to, point: Point(x: 900, y: 120)), route: .curved, color: .purple, lineWidth: 5)
        (line.dash, line.label, line.showsLength) = (.dotted, "leads to", true)
        line.bend = LineBend(0.25)
        (line.labelBeside, line.loop, line.tip) = (true, 40, .open)
        return line
    }

    private static let stroke = Stroke(
        inkType: "com.apple.ink.watercolor", color: RGBA(r: 0.1, g: 0.2, b: 0.3, a: 0.4), createdAt: 1_700_000_000.25,
        transform: .init(a: 1.5, b: 0.1, c: -0.1, d: 1.5, tx: 12, ty: 700),
        mask: .init(evenOdd: true, elements: [.move(x: 0, y: 0), .line(x: 90, y: 0), .line(x: 0, y: 90), .close]),
        randomSeed: 4_000_000_000,
        points: (0..<9).map { i in
            let at = Double(i)
            return StrokePoint(
                x: at * 9.7, y: at * at, timeOffset: at / 120, width: 3 + at / 3, height: 4, opacity: 0.9,
                force: 1.1, azimuth: 0.7, altitude: 0.8, secondaryScale: 1.2, threshold: 0.3)
        })

    // MARK: Whether it is everything

    /// The fields that can be empty and are so everywhere on the board, such as "Shape.dash".
    static func unused(in board: Board) -> [String] {
        var (used, seen) = (Set<String>(), Set<String>())
        func look(at value: Any) {
            let mirror = Mirror(reflecting: value)
            for child in mirror.children {
                let inner = Mirror(reflecting: child.value)
                if inner.displayStyle == .optional, let name = child.label, mirror.displayStyle == .struct {
                    let field = "\(mirror.subjectType).\(name)"
                    seen.insert(field)
                    if !inner.children.isEmpty { used.insert(field) }
                }
                look(at: child.value)
            }
        }
        look(at: board)
        return seen.subtracting(used).sorted()
    }

    /// The kinds of item it has.
    static func kinds(in board: Board) -> Set<String> {
        Set(board.items.compactMap { Mirror(reflecting: $0.content).children.first?.label })
    }

    /// Where two boards are not the same, such as "items.3.content.sticky.color.r: 0.5 is 0.4".
    static func differences(_ a: Board, _ b: Board) -> [String] {
        func compare(_ a: Any, _ b: Any, at path: String) -> [String] {
            let (mine, theirs) = (Array(Mirror(reflecting: a).children), Array(Mirror(reflecting: b).children))
            if mine.isEmpty || mine.count != theirs.count {
                return "\(a)" == "\(b)" ? [] : ["\(path): \(a) is \(b)"]
            }
            return zip(mine, theirs).enumerated().flatMap { place, pair in
                compare(pair.0.value, pair.1.value, at: "\(path).\(pair.0.label ?? "\(place)")")
            }
        }
        return compare(a, b, at: "board")
    }
}
