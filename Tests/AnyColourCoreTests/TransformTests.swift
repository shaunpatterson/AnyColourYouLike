import AnyColourCore
import Foundation
import Testing

private func box(_ x: Double, _ y: Double) -> Item {
    Item(content: .shape(Shape(kind: .rectangle, frame: Rect(x: x, y: y, width: 100, height: 40))))
}

private func drag(_ c: CanvasController, _ from: Point, _ to: Point) {
    c.pointerDown(at: from, time: 0)
    c.pointerMoved(to: to, time: 0.05)
    c.pointerUp(at: to, time: 0.1)
}

struct RotationTests {
    @Test func rotationChangesBoundsHitTestingAndSurvivesSaving() async throws {
        let e = Editor(board: Board(title: "t", items: [box(0, 0)]))
        e.selectAll()
        e.rotate(by: .pi / 2)
        let item = e.board.items[0]
        #expect(abs(item.bounds.width - 40) < 1e-9 && abs(item.bounds.height - 100) < 1e-9)
        #expect(item.frame.width == 100, "the unrotated size is kept")
        #expect(item.isHit(at: Point(x: 50, y: 65), tolerance: 0))
        #expect(!item.isHit(at: Point(x: 5, y: 20), tolerance: 0))

        let url = FileManager.default.temporaryDirectory.appending(path: "\(UUID()).anycolour")
        defer { try? FileManager.default.removeItem(at: url) }
        try await BoardStore(url: url).save(e.board)
        #expect(try await BoardStore(url: url).load() == e.board)
        e.resetRotation()
        #expect(e.board.items[0].rotation == 0)
    }

    @Test func turningAGroupOrbitsItsMembersAndLeavesInkPointsAlone() {
        let point = StrokePoint(
            x: 200, y: 20, timeOffset: 0, width: 2, height: 2, opacity: 1, force: 1, azimuth: 0, altitude: 1,
            secondaryScale: 1, threshold: 0)
        let stroke = Stroke(inkType: "com.apple.ink.pen", color: .black, createdAt: 0, randomSeed: 1, points: [point])
        let e = Editor(board: Board(title: "t", items: [box(0, 0), Item(content: .ink([stroke]))]))
        e.selectAll()
        let pivot = Point(x: 100, y: 20)
        e.rotate(by: .pi, around: pivot)
        #expect(e.board.items[0].frame.center.distance(to: Point(x: 150, y: 20)) < 1e-9)
        guard case .ink(let turned) = e.board.items[1].content else { return }
        #expect(turned[0].points == [point])
        #expect(turned[0].boardPoints[0].distance(to: Point(x: 0, y: 20)) < 1e-9)
    }

    @Test func draggingTheHandleRotatesAndSettlesOnFifteenDegrees() throws {
        let e = Editor(board: Board(title: "t", items: [box(100, 100)]))
        let c = CanvasController(editor: e)
        e.selectAll()
        let handle = try #require(c.rotationHandle)
        // From straight above the centre to 89 degrees round, which snaps to 90.
        let angle = -Double.pi / 180
        drag(c, handle, Point(x: 150 + 60 * cos(angle), y: 120 + 60 * sin(angle)))
        #expect(abs(e.board.items[0].rotation - .pi / 2) < 1e-9)
        e.undo()
        #expect(e.board.items[0].rotation == 0, "the whole turn is one undo step")
    }
}

struct LineEndTests {
    @Test func draggingAnEndReattachesAndDetaches() {
        let shapes = [box(0, 0), box(300, 0), box(300, 300)]
        let e = Editor(board: Board(title: "t", items: shapes))
        let c = CanvasController(editor: e)
        let line = e.insert(
            .connector(
                Connector(
                    start: .init(item: shapes[0].id, point: .zero), end: .init(item: shapes[1].id, point: .zero))))
        func current() -> Connector? {
            guard case .connector(let value) = e.item(line)?.content else { return nil }
            return value
        }
        #expect(c.rotationHandle == nil && c.handle(at: .zero) == nil, "a lone line shows only its ends")
        drag(c, current()?.end.point ?? .zero, Point(x: 350, y: 320))
        #expect(current()?.end.item == shapes[2].id)
        drag(c, current()?.end.point ?? .zero, Point(x: 600, y: 600))
        #expect(current()?.end.item == nil && current()?.end.point == Point(x: 600, y: 600))
        // Both ends on one item would collapse the line, so the second stays loose.
        drag(c, current()?.end.point ?? .zero, Point(x: 50, y: 20))
        #expect(current()?.end.item == nil && current()?.start.item == shapes[0].id)
    }

    @Test(arguments: [true, false])
    func aCapturedStrokeBecomesAShapeOnlyWhenHeld(held: Bool) {
        let c = CanvasController(editor: Editor(board: Board(title: "t")))
        let points = [0.0, 100, 200].map { x in
            StrokePoint(
                x: x, y: 0, timeOffset: x / 1_000, width: 3, height: 3, opacity: 1, force: 1, azimuth: 0, altitude: 1,
                secondaryScale: 1, threshold: 0)
        }
        c.commit(
            Stroke(inkType: "com.apple.ink.pen", color: .black, createdAt: 0, randomSeed: 1, points: points),
            heldStill: held)
        let isLine =
            if case .connector = c.editor.board.items.first?.content { true } else { false }
        #expect(isLine == held)
    }
}
