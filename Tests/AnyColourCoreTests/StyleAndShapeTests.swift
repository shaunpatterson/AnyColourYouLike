import AnyColourCore
import Foundation
import Testing

private let frame = Rect(x: 0, y: 0, width: 100, height: 100)

private func stroke(_ points: [Point]) -> Stroke {
    let controls = points.map { p in
        StrokePoint(
            x: p.x, y: p.y, timeOffset: 0, width: 4, height: 4, opacity: 1, force: 1, azimuth: 0, altitude: 1,
            secondaryScale: 1, threshold: 0)
    }
    return Stroke(inkType: "com.apple.ink.pen", color: .red, createdAt: 0, randomSeed: 1, points: controls)
}

private func everyKind() -> Editor {
    Editor(
        board: Board(
            title: "t",
            items: [
                .shape(Shape(kind: .rectangle, frame: frame)),
                .sticky(Sticky(frame: frame)),
                .text(TextBox(frame: frame)),
                .table(Table(frame: frame, rows: 1, columns: 2)),
                .connector(Connector(start: .init(point: .zero), end: .init(point: Point(x: 9, y: 9)))),
                .ink([stroke([.zero, Point(x: 5, y: 5)])]),
                .link(LinkCard(frame: frame, url: "https://example.com", title: "example.com")),
                .picture(Picture(frame: frame, asset: "a")),
            ].map { Item(content: $0) }))
}

struct StyleTests {
    @Test func colourAppliesToWhateverEachKindDraws() {
        let e = everyKind()
        e.selectAll()
        e.setColor(.green)
        let contents = e.board.items.map(\.content)
        guard case .shape(let shape) = contents[0], case .sticky(let sticky) = contents[1],
            case .text(let text) = contents[2], case .table(let table) = contents[3],
            case .connector(let line) = contents[4], case .ink(let ink) = contents[5]
        else {
            Issue.record("item order changed")
            return
        }
        #expect(
            [shape.fill, sticky.color, text.style.color, table.lineColor, line.color, ink[0].color]
                .allSatisfy { $0 == .green })
        e.setStrokeColor(.purple)
        e.setTextStyle { $0.bold = true }
        guard case .shape(let outlined) = e.board.items[0].content else { return }
        #expect(outlined.stroke == .purple && outlined.textStyle.bold)
    }

    @Test func pastedStyleKeepsContentButTakesTheLook() {
        let e = everyKind()
        let source = e.board.items[0].id
        e.selection = [source]
        e.setColor(.orange)
        e.setStrokeColor(.black)
        e.copyStyle()
        e.selectAll()
        e.pasteStyle()
        guard case .sticky(let sticky) = e.board.items[1].content,
            case .connector(let line) = e.board.items[4].content, case .table(let table) = e.board.items[3].content
        else { return }
        #expect(sticky.color == .orange && line.color == .black && table.lineColor == .black)
        #expect(e.board.items[1].frame == frame)
        // Styles read from other kinds carry across too.
        for id in e.board.items.map(\.id) {
            e.selection = [id]
            e.copyStyle()
            e.pasteStyle()
        }
        #expect(e.board.items.count == 8)
    }

    @Test func textIsSetPerKindAndPerCell() {
        let e = everyKind()
        for item in e.board.items { e.setText("x", of: item.id, cell: 1) }
        #expect(e.board.items.map(\.text) == ["x", "x", "x", "x", "x", "", "x https://example.com", ""])
        for card in [
            Item.Content.file(FileCard(frame: frame, asset: "a", name: "n")),
            .board(BoardCard(frame: frame, board: UUID(), title: "t")),
        ] {
            let id = e.insert(card)
            e.setText("renamed", of: id)
            #expect(e.item(id)?.text == "renamed")
        }
        e.setText("ignored", of: e.board.items[3].id, cell: 9)
        #expect(e.board.items[3].text == "x")
    }

    @Test func scenesAndBoardSettingsAreUndoable() {
        let e = everyKind()
        e.addScene(named: "a", rect: frame)
        e.addScene(named: "b", rect: frame)
        let second = e.board.scenes[1].id
        e.moveScene(second, by: -5)
        e.renameScene(second, to: "first")
        #expect(e.board.scenes.map(\.name) == ["first", "a"])
        e.removeScene(second)
        #expect(e.board.scenes.map(\.name) == ["a"])
        e.rename("renamed")
        e.setBackground(.black)
        e.setShowsGrid(false)
        #expect(e.board.title == "renamed" && e.board.background == .black && !e.board.showsGrid)
        for _ in 0..<3 { e.undo() }
        #expect(e.board.title == "t" && e.board.background == .white && e.board.showsGrid)
    }

    @Test func cutPasteAndDuplicate() {
        let e = everyKind()
        e.selection = [e.board.items[0].id]
        e.cut()
        #expect(e.board.items.count == 7 && e.canPaste)
        e.paste()
        e.paste()
        #expect(e.board.items.count == 9)
        #expect(e.board.items.suffix(2).map(\.frame.x) == [24, 48], "each paste steps further")
        e.duplicate()
        #expect(e.board.items.count == 10 && e.selection.count == 1)
    }
}

struct ShapeRecognitionTests {
    private func outline(_ count: Int, _ at: (Double) -> Point) -> Stroke {
        stroke((0...count).map { at(Double($0) / Double(count)) })
    }

    @Test func roughOutlinesBecomeShapes() {
        let circle = outline(60) { t in
            Point(x: 100 + 80 * cos(t * 2 * .pi), y: 100 + 80 * sin(t * 2 * .pi))
        }
        guard case .shape(let ellipse) = ShapeRecognizer.recognize(circle) else {
            Issue.record("expected an ellipse")
            return
        }
        #expect(ellipse.kind == .ellipse && ellipse.fill == nil && ellipse.stroke == .red)

        let corners = [Point.zero, Point(x: 120, y: 0), Point(x: 120, y: 80), Point(x: 0, y: 80), .zero]
        let square = outline(80) { t in
            let side = min(3, Int(t * 4))
            let f = t * 4 - Double(side)
            let (a, b) = (corners[side], corners[side + 1])
            return Point(x: a.x + (b.x - a.x) * f, y: a.y + (b.y - a.y) * f)
        }
        guard case .shape(let rectangle) = ShapeRecognizer.recognize(square) else {
            Issue.record("expected a rectangle")
            return
        }
        #expect(rectangle.kind == .rectangle)
    }

    @Test func scribblesStayAsInk() {
        let zigzag = outline(40) { t in Point(x: t * 200, y: Int(t * 40).isMultiple(of: 2) ? 0 : 60) }
        let open = outline(40) { t in Point(x: 100 * cos(t * .pi), y: 100 * sin(t * .pi)) }
        let dot = stroke([.zero, Point(x: 1, y: 1), Point(x: 2, y: 2)])
        for s in [zigzag, open, dot] { #expect(ShapeRecognizer.recognize(s) == nil) }
    }
}

struct RouteTests {
    @Test(arguments: Connector.Route.allCases)
    func everyRouteJoinsItsEndsAndCanBeHitAndMoved(route: Connector.Route) throws {
        let connector = Connector(
            start: .init(point: .zero), end: .init(point: Point(x: 200, y: 100)), route: route)
        let line = connector.polyline
        #expect(line.first == .zero && line.last == Point(x: 200, y: 100))
        var item = Item(content: .connector(connector))
        let middle = try #require(line.dropFirst(line.count / 2).first)
        #expect(item.isHit(at: middle, tolerance: 2))
        #expect(!item.isHit(at: Point(x: 190, y: 5), tolerance: 2))
        item.frame = item.frame.offsetBy(Point(x: 10, y: 10))
        guard case .connector(let moved) = item.content else { return }
        #expect(moved.start.point == Point(x: 10, y: 10) && moved.end.point == Point(x: 210, y: 110))
    }

    @Test func aFlatLineStillMovesOnItsFlatAxis() {
        var item = Item(
            content: .connector(Connector(start: .init(point: .zero), end: .init(point: Point(x: 9, y: 0)))))
        item.frame = item.frame.offsetBy(Point(x: 0, y: 30))
        guard case .connector(let moved) = item.content else { return }
        #expect(moved.start.point.y == 30 && moved.end.point.y == 30)
    }
}
