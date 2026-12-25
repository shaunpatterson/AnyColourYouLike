import AnyColourCore
import Foundation

/// Boards that somebody could have made.
extension Choices {
    /// Any items, and arrows and cells holding some of them, as they stand after an edit.
    func board() -> Board { board(atMost: 14) }

    func board(atMost limit: Int) -> Board { board(atMost: limit, assets: []) }

    func board(atMost limit: Int, assets: [String]) -> Board {
        var board = Board(title: words())
        board.id = uuid()
        board.layers = several(upTo: 3) { _ in
            var layer = Layer(id: uuid(), name: words())
            (layer.hidden, layer.locked) = (once(in: 6), once(in: 6))
            return layer
        }
        let groups = [uuid(), uuid()]
        several(upTo: limit) { _ in
            var item = Item(id: uuid(), content: content(among: board.items, assets: assets))
            decorate(&item, on: board, groups)
            board.items.append(item)
        }
        board.scenes = several(upTo: 3) { _ in BoardScene(id: uuid(), name: words(), rect: rect()) }
        if once(in: 3) { board.background = color() }
        board.showsGrid = below(2) == 0
        board.paper = maybe { pick(Paper.self) }
        board.scale = maybe(scale)
        board.appearance = maybe { pick([.light, .dark]) }
        let editor = Editor(board: board)
        editor.change { $0.title += "." }
        return editor.board
    }

    private func decorate(_ item: inout Item, on board: Board, _ groups: [UUID]) {
        if once(in: 4) { item.group = pick(groups) }
        // Only in a file that somebody made by hand.
        if once(in: 60), let other = board.items.last { item.group = other.id }
        item.locked = once(in: 10)
        switch item.content {
        case .ink, .connector: break
        default: if once(in: 3) { item.rotation = number(-3...3) }
        }
        item.meta = ItemMeta(
            opacity: once(in: 5) ? number(0.1...1) : nil, link: once(in: 6) ? "https://example.com/" : nil,
            layer: once(in: 3) ? board.layers.first?.id : nil, votes: once(in: 5) ? 1 + below(9) : nil,
            comment: once(in: 6) ? words() : nil)
        item.meta.cover = maybe { true }
        if once(in: 3), let cell = cell(on: board) { item.meta.cell = cell }
        let frames = board.items.filter(\.isContainer)
        if once(in: 2), !frames.isEmpty { item.meta.container = pick(frames).id }
        let notes = board.items.filter(\.isNote)
        if item.isInk, once(in: 2), !notes.isEmpty { item.meta.container = pick(notes).id }
    }

    /// The board with far more of one thing on it than anybody would put there.
    func inflated(_ board: Board) -> Board {
        var board = board
        let count = pick([1_000, 10_000])
        note("with \(count) of something")
        switch below(5) {
        case 0:
            var table = Table(frame: rect(), rows: 1, columns: 1, textStyle: style())
            table.resize(rows: below(2) == 0 ? 1 : count, columns: 1)
            if table.rows == 1 { table.resize(rows: 1, columns: count) }
            for i in table.cells.indices { table.cells[i] = "cell" }
            board.items.append(Item(id: uuid(), content: .table(table)))
        case 1:
            // Every step of a case draws it several times over.
            let text = String(String(repeating: words() + "w ", count: count).prefix(10_000))
            board.items.append(
                Item(id: uuid(), content: .sticky(Sticky(frame: rect(), text: text, textStyle: style()))))
        case 2:
            var line = stroke()
            line.points = (0..<count).map { strokePoint($0, 5 + Double($0 % 7)) }
            // PencilKit takes the square of the times that a line crosses itself to cut a piece out of it.
            line.mask = nil
            board.items.append(Item(id: uuid(), content: .ink([line])))
        case 3:
            let line = stroke()
            board.items.append(Item(id: uuid(), content: .ink(Array(repeating: line, count: count / 10))))
        default:
            let made = (0..<count).map { n in
                Item(id: uuid(), content: .sticky(Sticky(frame: Rect(x: Double(n), y: 0, width: 200, height: 90))))
            }
            board.items += made
        }
        return board
    }

    func cell(on board: Board) -> CellAnchor? {
        let tables = board.items.compactMap { item -> (UUID, Table)? in
            if case .table(let table) = item.content { (item.id, table) } else { nil }
        }
        guard !tables.isEmpty else { return nil }
        let (id, table) = pick(tables)
        return CellAnchor(table: id, row: below(table.rows), column: below(table.columns))
    }

    func content(among items: [Item], assets: [String]) -> Item.Content {
        switch below(assets.isEmpty ? 8 : 10) {
        case 0: return rich(.shape(shape()))
        case 1: return rich(.sticky(Sticky(frame: rect(), text: words(), color: color(), textStyle: style())))
        case 2: return rich(.text(TextBox(frame: rect(), text: words(), style: style())))
        case 3: return .ink([stroke()] + several(upTo: 4) { _ in stroke() })
        case 4: return .connector(connector(among: items))
        case 5: return .table(table())
        case 6: return .link(LinkCard(frame: rect(), url: "https://example.com/\(below(9))", title: words()))
        case 7: return .board(BoardCard(frame: rect(), board: uuid(), title: words()))
        case 8: return .picture(picture(pick(assets)))
        default: return .file(FileCard(frame: rect(), asset: pick(assets), name: words() + pick([".txt", ".mov", ""])))
        }
    }

    private func picture(_ asset: String) -> Picture {
        var picture = Picture(frame: rect(), asset: asset)
        if below(2) == 1 { picture.crop = Rect(x: 0.1, y: 0.2, width: 0.5, height: 0.4) }
        picture.page = maybe { 1 + below(3) }
        picture.mask = maybe { pick(Shape.Kind.self) }
        picture.flipHorizontal = maybe { true }
        picture.scale = maybe(pictureScale).flatMap(\.self)
        return picture
    }

    private func shape() -> Shape {
        var shape = Shape(
            kind: pick(Shape.Kind.self), frame: rect(), fill: maybe(color), stroke: maybe(color),
            lineWidth: number(0...20), text: words(), textStyle: style())
        shape.dash = maybe { pick(LineDash.self) }
        shape.shadow = maybe { true }
        shape.flipVertical = maybe { true }
        if once(in: 5) { (shape.kind, shape.container) = (.rectangle, true) }
        if shape.kind == .custom {
            shape.path = [
                .move(x: 0, y: 0), .line(x: number(0...1), y: 1), .quad(cx: 1, cy: number(-1...2), x: 1, y: 0), .close,
                .move(x: 0.2, y: 0.2), .cubic(c1x: 0.4, c1y: 0, c2x: number(0...1), c2y: 1, x: 0.8, y: 0.8), .close,
            ]
        }
        return shape
    }

    /// Text with some of it formatted.
    private func rich(_ content: Item.Content) -> Item.Content {
        var content = content
        if below(2) == 1, var words = content.richText {
            several(upTo: 4) { _ in format(&words) }
            content.richText = words
        }
        return content
    }

    /// Also ones that no picture can have.
    func pictureScale() -> PictureScale? {
        PictureScale(
            width: pick([1e-6, 12, 40_000_000, 1e9, 0, .nan]), height: number(0.001...1e6),
            unit: pick(BoardScale.Unit.self), bar: maybe { pick(PictureScale.Corner.self) })
    }

    func scale() -> BoardScale { BoardScale(unit: pick(BoardScale.Unit.self), ratio: pick([1, 0.001, 50, 1_000_000])) }

    func due() -> DueDate? {
        DueDate(year: 1 + below(9_999), month: 1 + below(13), day: 1 + below(31), minute: maybe { below(1_440) })
    }

    func format(_ text: inout RichText) {
        let start = below(text.length + 1)
        let range = start..<(start + below(text.length - start + 1))
        switch below(6) {
        case 0:
            let (big, bright) = (number(4...80), color())
            text.restyle(range) { style in (style.size, style.bold, style.highlight) = (big, true, bright) }
        case 1: text.setLink("https://example.com/", in: range)
        case 2: text.setList(pick(TextLine.List.self), lines: text.lines(in: range))
        case 3: text.indent(by: below(5) - 1, lines: text.lines(in: range))
        case 4: text.setDue(due(), line: text.lines(in: range).lowerBound)
        default: text.toggleCheck(line: text.lines(in: range).lowerBound)
        }
    }

    func table() -> Table {
        let (rows, columns) = (1 + below(4), 1 + below(4))
        var table = Table(frame: rect(), rows: rows, columns: columns, textStyle: style(), lineColor: color())
        for i in table.cells.indices where once(in: 3) { table.cells[i] = words() }
        table.header = maybe { true }
        if once(in: 3) { table.setWidth(number(10...300), ofColumn: below(columns)) }
        if once(in: 3) {
            let fill = color()
            table.restyle([below(rows * columns)]) { $0.fill = fill }
        }
        return table
    }

    func connector(among items: [Item]) -> Connector {
        // Lines cannot be attached to lines.
        let held = items.filter { item in if case .connector = item.content { false } else { true } }
        func end() -> Connector.End {
            Connector.End(item: once(in: 2) && !held.isEmpty ? pick(held).id : nil, point: point(), arrow: once(in: 2))
        }
        var line = Connector(
            start: end(), end: end(), route: pick(Connector.Route.self), color: color(), lineWidth: number(0.5...20))
        line.dash = maybe { pick(LineDash.self) }
        line.label = maybe(words)
        line.showsLength = maybe { true }
        line.labelBeside = maybe { true }
        line.loop = once(in: 4) ? number(-200...200) : nil
        line.tip = maybe { pick(Connector.Tip.self) }
        return line
    }

    func stroke() -> Stroke {
        let start = point()
        let width = number(1...30)
        let points = [strokePoint(0, width)] + several(upTo: 24) { strokePoint($0 + 1, width) }
        var stroke = Stroke(
            inkType: pick(PenKind.self).rawValue, color: color(), createdAt: 1_700_000_000 + Double(below(1_000)),
            transform: .init(a: 1, b: 0, c: 0, d: 1, tx: start.x, ty: start.y), randomSeed: UInt32(below(1 << 31)),
            points: points)
        if once(in: 5) {
            stroke.mask = .init(
                evenOdd: once(in: 2),
                elements: [.move(x: 0, y: 0), .line(x: 200, y: 0), .line(x: number(0...200), y: 200), .close])
        }
        return stroke
    }

    private func strokePoint(_ i: Int, _ width: Double) -> StrokePoint {
        StrokePoint(
            x: Double(below(200)), y: Double(below(200)), timeOffset: Double(i) / 60, width: width, height: width,
            opacity: 1, force: 1, azimuth: 0, altitude: 1, secondaryScale: 1, threshold: 0)
    }

    func point() -> Point { Point(x: number(-2_000...2_000), y: number(-2_000...2_000)) }

    func rect() -> Rect {
        let corner = point()
        return Rect(x: corner.x, y: corner.y, width: number(1...600), height: number(1...600))
    }

    func color() -> RGBA {
        pick([.black, .white, .yellow, .red, RGBA(r: 1.2, g: -0.1, b: 0.5), RGBA(r: 0, g: 0, b: 0, a: 0.3)])
    }

    func style() -> TextStyle {
        var style = TextStyle(
            size: pick([17, 4, 13, 48, 200]), bold: once(in: 3), italic: once(in: 3),
            alignment: pick(TextStyle.Alignment.self), list: pick(TextStyle.List.self), color: color(),
            font: maybe { pick(["Helvetica", "Zapfino", "No Such Font"]) }, underline: maybe { true })
        style.strikethrough = maybe { true }
        style.highlight = once(in: 4) ? color() : nil
        return style
    }
}
