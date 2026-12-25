import Foundation
import Testing

@testable import AnyColourCore

/// Drawing along a set square and a protractor, and with a compass.
struct GeometryToolTests {
    let c = CanvasController(editor: Editor(board: Board(title: "Maths")))

    /// Lays a tool with `place` at 400, 400 of the board.
    func lay(_ kind: GeometryTool.Kind, turned: Double) {
        c.toggleGeometry(kind, in: Rect(x: 0, y: 0, width: 800, height: 800))
        c.moveGeometry(by: Point(x: 400, y: 400) - (c.geometry?.place ?? .zero))
        c.setGeometryTurn(turned)
    }

    /// Where something `along` the baseline and `up` from it is in view, both in view points.
    func view(_ along: Double, _ up: Double) -> Point {
        guard let tool = c.geometry else { return .zero }
        return c.viewport.toView(tool.toBoard(Point(x: along, y: -up), zoom: c.viewport.zoom))
    }

    /// Draws with the pen through `places` in view, trembling a little as a hand does.
    func draw(_ places: [Point]) {
        c.tool = .pen
        c.pointerDown(at: places[0], time: 0)
        var time = 0.0
        for (a, b) in zip(places, places.dropFirst()) {
            for i in 1...20 {
                time += 0.01
                let part = Double(i) / 20
                let p = Point(x: a.x + (b.x - a.x) * part, y: a.y + (b.y - a.y) * part)
                c.pointerMoved(to: p + Point(x: sin(Double(i)), y: cos(Double(i) * 2)), time: time)
            }
        }
        // Held at the end, which asks for a shape anywhere else.
        c.pointerUp(at: places[places.count - 1], time: time + 2)
    }

    var ink: [Stroke] {
        c.editor.board.items.flatMap { item in
            if case .ink(let strokes) = item.content { strokes } else { [Stroke]() }
        }
    }

    func degrees(_ points: [Point]) -> Double {
        let d = points[points.count - 1] - points[0]
        return atan2(-d.y, d.x) * 180 / .pi
    }

    // MARK: Set square

    @Test(arguments: [GeometryTool.Kind.setSquare45, .setSquare60], [(0.0, 1.0), (17, 0.25), (200, 5)])
    func inkBesideAnEdgeLiesOnIt(kind: GeometryTool.Kind, look: (turned: Double, zoom: Double)) throws {
        let (turned, zoom) = look
        c.viewport.zoom = zoom
        lay(kind, turned: turned)
        let tool = try #require(c.geometry)
        let corners = tool.corners.map { tool.toBoard($0, zoom: zoom) }
        let sides = [(0, 1), (0, 2), (1, 2)]
        for (a, b) in sides {
            let (from, to) = (c.viewport.toView(corners[a]), c.viewport.toView(corners[b]))
            // Beside the edge and outside the tool, from near one end to near the other, drifting off a little.
            let middle = corners.reduce(.zero, +)
            let inside = c.viewport.toView(Point(x: middle.x / 3, y: middle.y / 3))
            func beside(_ part: Double, _ far: Double) -> Point {
                let p = Point(x: from.x + (to.x - from.x) * part, y: from.y + (to.y - from.y) * part)
                let away = p - inside
                let size = away.distance(to: .zero)
                return p + Point(x: away.x / size * far, y: away.y / size * far)
            }
            draw([beside(0.2, 5), beside(0.8, 12)])
            let points = try #require(ink.last).boardPoints
            let furthest = points.map { distance(from: $0, toSegment: corners[a], corners[b]) }.max() ?? 1
            #expect(furthest < 0.1, "\(furthest) board units from the edge")
            #expect(points.pathLength * zoom > 0.5 * from.distance(to: to))
        }
        #expect(ink.count == 3 && c.editor.board.items.allSatisfy(\.isInk), "held at the end, it is ink all the same")
    }

    @Test func aLineStopsWhereTheEdgeDoes() throws {
        lay(.setSquare45, turned: 0)
        draw([view(100, -5), view(400, -5)])
        let points = try #require(ink.first).boardPoints
        #expect(points.map(\.x).max() == 640 && points.allSatisfy { abs($0.y - 400) < 1e-9 })
        #expect(zip(points, points.dropFirst()).allSatisfy { $0 != $1 }, "no blot at the end")
    }

    @Test func whatIsShownWhileDrawingIsWhatIsKept() throws {
        lay(.setSquare45, turned: 0)
        c.tool = .pen
        c.pointerDown(at: view(40, -6), time: 0)
        for x in stride(from: 45.0, through: 200, by: 5) { c.pointerMoved(to: view(x, -6), time: x / 100) }
        let live = try #require(c.liveStroke)
        #expect(live.boardPoints.allSatisfy { abs($0.y - 400) < 1e-9 })
        c.pointerUp(at: view(200, -6), time: 3)
        #expect(ink == [live])
    }

    /// Pencil strokes come from PencilKit in view coordinates, with a transform to the board.
    @Test(arguments: [Tool.pen, .select])
    func aPencilStrokeKeepsItsPressureAndItsTransform(tool: Tool) throws {
        c.viewport = Viewport(origin: Point(x: 300, y: 300), zoom: 2)
        lay(.setSquare45, turned: 0)
        c.tool = tool
        var stroke = c.pens.stroke(began: 5)
        stroke.transform = .init(a: 0.5, b: 0, c: 0, d: 0.5, tx: 300, ty: 300)
        stroke.points = (0...30).map { i in
            var point = c.pens.point(view(20 + Double(i) * 5, -4), at: Double(i) / 100)
            (point.width, point.force) = (3 + Double(i) / 10, Double(i) / 30)
            return point
        }
        c.finishPencil(stroke, heldStill: true)
        let kept = try #require(ink.first)
        #expect(kept.transform == stroke.transform && kept.createdAt == 5 && kept.randomSeed == stroke.randomSeed)
        #expect(kept.points.map(\.width) == stroke.points.map(\.width))
        #expect(kept.points.map(\.force) == stroke.points.map(\.force))
        #expect(kept.boardPoints.allSatisfy { abs($0.y - 400) < 1e-9 })
    }

    // MARK: Ink that is not along an edge

    /// Along the baseline and up from it, for the beginning and the end.
    @Test(arguments: [
        ("beyond reach of the edge", [20.0, -18, 200, -18]), ("away from the edge", [100, -5, 110, -90]),
        ("a mark at the edge", [100, -12, 101, -1]), ("nowhere near", [-60, -60, -20, -200]),
    ])
    func inkAwayFromTheToolsIsUntouched(what: String, path: [Double]) throws {
        lay(.setSquare45, turned: 0)
        c.snapsToShapes = false
        let places = [view(path[0], path[1]), view(path[2], path[3])]
        draw(places)
        let kept = try #require(ink.last).boardPoints
        c.toggleGeometry(.setSquare45, in: nil)
        #expect(c.geometry == nil)
        draw(places)
        #expect(ink.count == 2 && ink[1].boardPoints == kept, "\(what)")
    }

    @Test func writingUnderTheEdgeStaysWriting() throws {
        lay(.setSquare45, turned: 0)
        let waves = (0...24).map { i in view(20 + Double(i) * 5, i.isMultiple(of: 2) ? -5 : -20) }
        draw(waves)
        let kept = try #require(ink.last).boardPoints
        #expect((kept.map(\.y).max() ?? 0) - (kept.map(\.y).min() ?? 0) > 10)
    }

    // MARK: Protractor

    @Test(arguments: [0.0, 30], [0.3, 1, 4])
    func anArmAtSixtyDegreesDrawsALineAtSixtyDegrees(turned: Double, zoom: Double) throws {
        c.viewport.zoom = zoom
        lay(.protractor, turned: turned)
        c.setGeometryAngle(60)
        let way = Point(x: cos(.pi / 3), y: sin(.pi / 3))
        draw([view(way.x * 10 + 4, way.y * 10), view(way.x * 160 + 6, way.y * 160)])
        let points = try #require(ink.first).boardPoints
        #expect(abs(degrees(points) - 60 - turned) < 0.1)
        #expect(points.pathLength * zoom > 140)
    }

    @Test func inkAlongTheCurveIsAnArcHoweverFastItWasDrawn() throws {
        lay(.protractor, turned: 40)
        c.tool = .pen
        // Four points for half a circle.
        c.pointerDown(at: view(175, 10), time: 0)
        for degrees in [50.0, 100, 150] {
            let angle = degrees * .pi / 180
            c.pointerMoved(to: view(172 * cos(angle), 172 * sin(angle)), time: degrees / 1_000)
        }
        c.pointerUp(at: view(-172, 0), time: 1)
        let points = try #require(ink.first).boardPoints
        let centre = Point(x: 400, y: 400)
        #expect(points.allSatisfy { abs($0.distance(to: centre) - GeometryTool.protractorRadius) < 0.01 })
        #expect(points.count > 60, "near enough together to be round")
        #expect(points.pathLength > 380)
    }
}
