import Foundation
import Testing

@testable import AnyColourCore

private let american = Locale(identifier: "en_US")

/// A map 400 by 300, on which two places 100 points apart are 1 km from each other.
struct MapFixture {
    let editor = Editor(board: Board(title: "Trip"))
    let map: UUID

    init() throws {
        map = editor.insert(
            .picture(Picture(frame: Rect(x: 100, y: 100, width: 400, height: 300), asset: "map")))
        let c = CanvasController(editor: editor)
        c.beginScaling(proportions: 4 / 3)
        try Self.put(.first, at: Point(x: 200, y: 200), c)
        try Self.put(.second, at: Point(x: 300, y: 200), c)
        c.finishScaling(meters: 1_000, unit: .kilometers)
    }

    static func put(_ mark: ScaleMarking.Mark, at p: Point, _ c: CanvasController) throws {
        let points = try #require(c.scalePoints)
        c.moveScalePoint(mark, by: p - (mark == .first ? points.first : points.second))
    }

    var picture: Picture {
        get throws {
            guard case .picture(let picture) = try #require(editor.item(map)).content else { throw CancellationError() }
            return picture
        }
    }

    /// What a line between the places on the board says.
    func words(_ a: Point, _ b: Point) -> String? {
        var line = Connector(start: .init(point: a), end: .init(point: b))
        line.showsLength = true
        guard case .connector(let shown) = editor.board.captioned(Item(content: .connector(line))).content
        else { return nil }
        return shown.label
    }

    /// Where a place on the source is now.
    func place(_ x: Double, _ y: Double) throws -> Point {
        let item = try #require(editor.item(map))
        return try #require(PagePlacement(item)).toBoard(Point(x: x, y: y))
    }

    func meters(_ a: Point, _ b: Point) throws -> Double {
        let line = Connector(start: .init(point: a), end: .init(point: b))
        return try #require(editor.board.ground(under: line)).length(along: [a, b])
    }
}

struct PictureScaleTests {
    /// The places the scale was set by, and two in a direction of their own, 300 across and 150 down.
    private static let pairs = [
        (0.25, 1 / 3.0, 0.5, 1 / 3.0, 1_000.0), (0.125, 0.25, 0.875, 0.75, 11_250_000.squareRoot()),
    ]

    private func expectTrue(_ map: MapFixture, _ how: String) throws {
        for (ax, ay, bx, by, meters) in Self.pairs {
            let (a, b) = (try map.place(ax, ay), try map.place(bx, by))
            let found = try map.meters(a, b)
            #expect(abs(found - meters) < 0.01 * meters, "\(how): \(found) is not \(meters)")
        }
    }

    @Test func aLineOnAMapSaysHowFarItIsOnTheGround() throws {
        let map = try MapFixture()
        map.editor.setScale(BoardScale(unit: .inches))
        #expect(map.words(Point(x: 200, y: 200), Point(x: 300, y: 200)) == "1 km")
        #expect(map.words(Point(x: 200, y: 200), Point(x: 225, y: 200)) == "0.25 km")
        #expect(map.words(Point(x: 200, y: 200), Point(x: 200, y: 350)) == "1.5 km")
        #expect(map.words(Point(x: 200, y: 200), Point(x: 572, y: 200)) == "5.17 in", "one end is beside the map")
        #expect(map.words(Point(x: 0, y: 0), Point(x: 72, y: 0)) == "1 in")
    }

    @Test func theScaleStaysRightWhateverIsDoneToTheMap() throws {
        let map = try MapFixture()
        try expectTrue(map, "as it was")
        map.editor.selection = [map.map]
        map.editor.resize(to: Rect(x: 0, y: 0, width: 1_000, height: 200))
        try expectTrue(map, "stretched")
        map.editor.crop(map.map, to: Rect(x: 0.1, y: 0.2, width: 0.8, height: 0.6))
        try expectTrue(map, "cropped")
        map.editor.rotate(by: .pi / 6)
        try expectTrue(map, "turned")
        map.editor.flip(.horizontal)
        try expectTrue(map, "flipped")
        map.editor.flip(.vertical)
        try expectTrue(map, "flipped again")
        map.editor.resize(to: Rect(x: -50, y: 30, width: 90, height: 700))
        try expectTrue(map, "stretched while turned")
    }

    @Test func aCroppedAndTurnedMapCanBeGivenItsScaleToo() throws {
        let editor = Editor(board: Board(title: ""))
        let picture = Picture(
            frame: Rect(x: 0, y: 0, width: 600, height: 100), asset: "a",
            crop: Rect(x: 0.5, y: 0, width: 0.5, height: 1))
        let id = editor.insert(.picture(picture))
        editor.rotate(by: 1)
        let c = CanvasController(editor: editor)
        // Twice as wide as high, and stretched to six times that.
        c.beginScaling(proportions: 2)
        let points = try #require(c.scalePoints)
        #expect(abs(points.first.distance(to: points.second) - 300) < 0.001, "in the part that shows")
        c.finishScaling(meters: 50, unit: .meters)
        guard case .picture(let made) = editor.item(id)?.content, let scale = made.scale else {
            Issue.record("no scale")
            return
        }
        #expect(abs(scale.width - 200) < 0.001 && abs(scale.height - 100) < 0.001)
        editor.undo()
        guard case .picture(let before) = editor.item(id)?.content else { return }
        #expect(before.scale == nil, "one step")
    }

    @Test func aCopyHasTheScaleToo() throws {
        let map = try MapFixture()
        map.editor.selection = [map.map]
        map.editor.duplicate()
        let copy = try #require(map.editor.board.items.last)
        let scale = try map.picture.scale
        #expect(copy.id != map.map && Ground(copy)?.scale == scale && scale != nil)
    }

    @Test func linesFromOneMapToAnotherGoByTheBoard() throws {
        let map = try MapFixture()
        map.editor.selection = [map.map]
        map.editor.duplicate()
        map.editor.selection = [try #require(map.editor.board.items.last).id]
        map.editor.resize(to: Rect(x: 600, y: 100, width: 400, height: 300))
        #expect(map.words(Point(x: 200, y: 200), Point(x: 700, y: 200)) == "500 pt")
        #expect(map.words(Point(x: 700, y: 200), Point(x: 800, y: 200)) == "1 km")
        // Laid over the first and twice as large, it is the one that shows.
        map.editor.resize(to: Rect(x: 100, y: 100, width: 800, height: 600))
        #expect(map.words(Point(x: 200, y: 200), Point(x: 300, y: 200)) == "0.5 km")
        map.editor.addLayer(named: "Hidden")
        let layer = try #require(map.editor.board.layers.last).id
        map.editor.moveSelection(toLayer: layer)
        map.editor.setLayer(layer, hidden: true)
        #expect(map.words(Point(x: 200, y: 200), Point(x: 300, y: 200)) == "1 km", "what is hidden is no map")
    }

    @Test func aPictureWithoutAScaleOnTheMapDoesNotGetInTheWay() throws {
        let map = try MapFixture()
        map.editor.insert(.picture(Picture(frame: Rect(x: 190, y: 190, width: 20, height: 20), asset: "pin")))
        #expect(map.words(Point(x: 200, y: 200), Point(x: 300, y: 200)) == "1 km")
    }

    @Test(arguments: [0.1, 1, 7]) func aLineDrawnOnAMapIsMeasuredAtAnyZoomAndStaysWhereItWasPut(zoom: Double) throws {
        let map = try MapFixture()
        let c = CanvasController(editor: map.editor)
        c.viewport.zoom = zoom
        c.tool = .connector(arrow: false)
        let (from, to) = (c.viewport.toView(Point(x: 200, y: 200)), c.viewport.toView(Point(x: 350, y: 200)))
        c.pointerDown(at: from, time: 0)
        c.pointerMoved(to: to, time: 0.1)
        #expect(c.measurement == "1.5 km, 0°")
        c.pointerUp(at: to, time: 0.2)
        guard case .connector(let line) = map.editor.selectedItems.first?.content else {
            Issue.record("no line")
            return
        }
        #expect(line.start.item == nil && line.end.item == nil, "not attached to the edge of the map")
        #expect(abs(line.start.point.x - 200) < 0.001 && abs(line.end.point.x - 350) < 0.001)
        // Pulling an end says it as well.
        c.pointerDown(at: to, time: 1)
        c.pointerMoved(to: c.viewport.toView(Point(x: 300, y: 200)), time: 1.1)
        #expect(c.measurement == "1 km, 0°")
        c.pointerUp(at: c.viewport.toView(Point(x: 300, y: 200)), time: 1.2)
    }

    @Test func aShapeDrawnOnAMapShowsItsSizeThereButTheMapDoesNotMeasureItself() throws {
        let map = try MapFixture()
        let c = CanvasController(editor: map.editor)
        c.tool = .shape(.rectangle)
        c.pointerDown(at: Point(x: 150, y: 150), time: 0)
        c.pointerMoved(to: Point(x: 350, y: 200), time: 0.1)
        #expect(c.measurement == "2 × 0.5 km")
        c.pointerUp(at: Point(x: 350, y: 200), time: 0.2)
        map.editor.selection = [map.map]
        c.pointerDown(at: Point(x: 500, y: 400), time: 1)
        c.pointerMoved(to: Point(x: 520, y: 420), time: 1.1)
        #expect(c.isDragging && c.measurement == nil, "this board has no units")
        c.pointerUp(at: Point(x: 520, y: 420), time: 1.2)
    }

    @Test func aLengthTypedForALineOnAMapIsOneOnTheGround() throws {
        let map = try MapFixture()
        let (a, b) = (Point(x: 200, y: 200), Point(x: 230, y: 240))
        let ground = try #require(map.editor.board.grounds.under([a, b]))
        let length = try #require(ground.boardLength(of: 1_000, from: a, to: b))
        #expect(abs(length - 100) < 0.001)
        #expect(ground.boardLength(of: 1e12, from: a, to: b) == nil)
    }

    @Test func aBarIsChosenAndTheScaleTakenAwayInOneStepEach() throws {
        let map = try MapFixture()
        map.editor.setScaleBar(.topLeft, of: map.map)
        #expect(try map.picture.scale?.bar == .topLeft)
        map.editor.setPictureScale(nil, of: map.map)
        #expect(try map.picture.scale == nil)
        map.editor.setScaleBar(.topLeft, of: map.map)
        #expect(try map.picture.scale == nil, "there is nothing to draw a bar by")
        map.editor.undo()
        #expect(try map.picture.scale?.bar == .topLeft)
        map.editor.undo()
        let plain = try map.picture.scale
        #expect(plain != nil && plain?.bar == nil)
        map.editor.undo()
        #expect(try map.picture.scale == nil)
        #expect(map.editor.board.items.count == 1)
    }

    @Test(arguments: [
        #"{"width":-1,"height":5,"unit":"meters"}"#, #"{"width":1e300,"height":5,"unit":"meters"}"#,
        #"{"width":0,"height":0}"#, #"{"width":"wide","height":5}"#, #""1 km""#, "[]", "null", "{}",
    ])
    func aScaleThatMakesNoSenseIsPassedOver(json: String) throws {
        #expect(try read(json).scale == nil)
    }

    @Test func unitsAndCornersOfANewerVersionDoNotLoseTheScale() throws {
        let scale = try read(#"{"width":40,"height":30,"unit":"leagues","bar":"middle"}"#).scale
        #expect(scale == PictureScale(width: 40, height: 30, unit: .meters))
    }

    private func read(_ scale: String) throws -> Picture {
        let json = """
            {"frame":{"x":0,"y":0,"width":4,"height":3},"asset":"a","crop":{"x":0,"y":0,"width":1,"height":1},
            "scale":\(scale)}
            """
        return try JSONDecoder().decode(Picture.self, from: Data(json.utf8))
    }

    @Test(arguments: [
        ("1 km", 1_000.0, BoardScale.Unit.kilometers), ("2,5", 2.5, .meters), ("1 mi", 1_609.344, .miles),
        ("6 ft 6 in", 1.9812, .feet),
    ])
    func theRealDistanceIsTypedInAnyUnit(typed: String, meters: Double, unit: BoardScale.Unit) throws {
        let locale = Locale(identifier: typed.contains(",") ? "de_DE" : "en_US")
        let read = try #require(BoardScale.meters(typed, in: .meters, locale: locale))
        #expect(abs(read.meters - meters) < 1e-9 * meters && read.unit == unit)
        #expect(BoardScale.meters("far", in: .meters, locale: american) == nil)
        #expect(BoardScale.meters("0 km", in: .meters, locale: american) == nil)
    }
}
