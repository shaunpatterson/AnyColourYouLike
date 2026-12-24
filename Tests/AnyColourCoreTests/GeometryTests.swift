import Foundation
import Testing

@testable import AnyColourCore

private func line(_ a: Point, _ b: Point, width: Double) -> Stroke {
    var stroke = pen([a, b])
    for i in stroke.points.indices { (stroke.points[i].width, stroke.points[i].height) = (width, width) }
    return stroke
}

private func isNear(_ a: [Point], _ b: [Point]) -> Bool {
    a.count == b.count && zip(a, b).allSatisfy { $0.distance(to: $1) < 1e-6 }
}

struct GeometryTests {
    /// Turning and stretching edit a transform. However they are mixed, the ink must land where the eye expects.
    @Test func inkTurnedStretchedAndTurnedAgainKeepsItsForm() {
        var stroke = pen([at(10, 20), at(110, 40), at(60, 90)])
        let pivot = at(7, -3)
        let source = Rect(x: 0, y: 10, width: 100, height: 50)
        let target = Rect(x: 20, y: -30, width: 300, height: 25)
        var expected = stroke.boardPoints
        stroke.rotate(by: 0.7, around: pivot)
        expected = expected.map { $0.rotated(by: 0.7, around: pivot) }
        stroke.apply(from: source, to: target)
        expected = expected.map { source.map($0, to: target) }
        stroke.rotate(by: -1.9, around: pivot)
        expected = expected.map { $0.rotated(by: -1.9, around: pivot) }
        #expect(isNear(stroke.boardPoints, expected))
        #expect(expected.allSatisfy { stroke.bounds.contains($0) })
    }

    /// A mark with no thickness has a box without height, as has a straight line: there is nothing to stretch.
    @Test func whatHasNoHeightIsMovedInsteadOfStretched() {
        var stroke = line(at(0, 5), at(10, 5), width: 0)
        stroke.apply(from: stroke.bounds, to: Rect(x: 100, y: 50, width: 20, height: 0))
        #expect(isNear(stroke.boardPoints, [at(100, 50), at(120, 50)]))
        var upright = line(at(5, 0), at(5, 10), width: 0)
        upright.apply(from: upright.bounds, to: Rect(x: 50, y: 100, width: 0, height: 20))
        #expect(isNear(upright.boardPoints, [at(50, 100), at(50, 120)]))
        #expect(
            Rect(x: 3, y: 3, width: 0, height: 0).map(at(3, 3), to: Rect(x: 7, y: 8, width: 5, height: 5)) == at(7, 8))
    }

    @Test func aTurnedBoxIsMeasuredFromItsFarthestCorners() {
        let box = Rect(x: 0, y: 0, width: 100, height: 40).rotated(by: .pi / 4)
        let side = 140 / 2.0.squareRoot()
        #expect(abs(box.width - side) < 1e-9 && abs(box.height - side) < 1e-9 && box.center == at(50, 20))
    }

    @Test func thickInkIsTouchedAndFramedAsWideAsItLooks() {
        let thick = line(at(0, 0), at(100, 0), width: 20)
        #expect(thick.bounds == Rect(x: -10, y: -10, width: 120, height: 20))
        #expect(thick.isHit(at: at(50, 9), tolerance: 0) && !thick.isHit(at: at(50, 11), tolerance: 0))
        #expect(thick.isHit(at: at(50, 11), tolerance: 2))
        // A dot, as one point and as the two a mouse click makes.
        for dot in [pen([at(5, 5)]), pen([at(5, 5), at(5, 5)])] {
            #expect(dot.isHit(at: at(6, 5), tolerance: 0) && !dot.isHit(at: at(8, 5), tolerance: 0))
        }
    }

    @Test(arguments: [
        (Connector.Route.straight, at(50, 30), at(50, 0)), (.elbow, at(50, 20), at(20, 30)),
        (.curved, at(29.7, 9.4), at(60, 14)),
    ])
    func linesAreTouchedWhereTheyAreDrawn(route: Connector.Route, on: Point, off: Point) {
        var connector = Connector(start: .init(point: .zero), end: .init(point: at(100, 60)), route: route)
        connector.lineWidth = 6
        let item = Item(content: .connector(connector))
        #expect(item.isHit(at: on, tolerance: 1) && !item.isHit(at: off, tolerance: 1))
        #expect(item.isHit(at: at(50, 30), tolerance: 0), "every route passes the middle")
        #expect(item.isHit(at: at(-3.5, 0), tolerance: 1) && !item.isHit(at: at(-4.5, 0), tolerance: 1))
    }

    @Test func everythingSelectedMovesAndGrowsTogether() {
        let frame = Rect(x: 10, y: 20, width: 80, height: 40)
        let flat = Connector(start: .init(point: at(10, 20)), end: .init(point: at(90, 20)))
        let upright = Connector(start: .init(point: at(10, 20)), end: .init(point: at(10, 60)))
        let contents: [Item.Content] = [
            .shape(Shape(kind: .star, frame: frame)), .sticky(Sticky(frame: frame)), .text(TextBox(frame: frame)),
            .picture(Picture(frame: frame, asset: "a")), .table(Table(frame: frame, rows: 1, columns: 1)),
            .link(LinkCard(frame: frame, url: "u", title: "t")), .file(FileCard(frame: frame, asset: "a", name: "n")),
            .board(BoardCard(frame: frame, board: UUID(), title: "t")), .connector(flat), .connector(upright),
        ]
        let editor = Editor(board: Board(title: "t", items: contents.map { Item(content: $0) }))
        editor.selectAll()
        editor.move(by: at(5, -7))
        #expect(editor.board.items.prefix(8).allSatisfy { $0.frame == frame.offsetBy(at(5, -7)) })
        #expect(editor.board.items[8].frame == Rect(x: 15, y: 13, width: 80, height: 0))
        #expect(editor.board.items[9].frame == Rect(x: 15, y: 13, width: 0, height: 40))
        editor.resize(to: Rect(x: 15, y: 13, width: 160, height: 120))
        #expect(editor.board.items.prefix(8).allSatisfy { $0.frame == Rect(x: 15, y: 13, width: 160, height: 120) })
        #expect(editor.board.items[8].frame == Rect(x: 15, y: 13, width: 160, height: 0))
        #expect(editor.board.items[9].frame == Rect(x: 15, y: 13, width: 0, height: 120))
    }
}

struct AligningTests {
    /// A small box is dragged to `drop`, a few points short of lining up with a large one far off on the other axis.
    @Test(arguments: [
        // Beside, by the middle; above and below, by the middle; then edge to edge, on each side.
        (at(996, 196), at(996, 200)), (at(196, 996), at(200, 996)), (at(204, -900), at(200, -900)),
        (at(404, 996), at(400, 996)), (at(-24, 996), at(-20, 996)), (at(996, 404), at(996, 400)),
        (at(996, -24), at(996, -20)),
    ])
    func aBoxLinesUpWithAFarOne(drop: Point, settled: Point) {
        let c = CanvasController(
            editor: Editor(
                board: Board(
                    title: "t",
                    items: [
                        Item(
                            content: .shape(Shape(kind: .rectangle, frame: Rect(x: 0, y: 0, width: 400, height: 400)))),
                        Item(content: .sticky(Sticky(frame: Rect(x: 2_000, y: 2_000, width: 20, height: 20)))),
                    ])))
        let grip = at(2_010, 2_010)
        c.pointerDown(at: grip, time: 0)
        c.pointerMoved(to: drop + at(10, 10), time: 0.1)
        #expect(c.guides.x != nil || c.guides.y != nil)
        c.pointerUp(at: drop + at(10, 10), time: 0.2)
        let frame = c.editor.board.items[1].frame
        #expect(at(frame.x, frame.y) == settled)
    }
}
