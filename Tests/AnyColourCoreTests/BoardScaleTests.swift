import Foundation
import Testing

@testable import AnyColourCore

private let american = Locale(identifier: "en_US")
private let german = Locale(identifier: "de_DE")

struct BoardScaleTests {
    @Test(arguments: [
        (BoardScale(unit: .inches), 144.0, "2 in"), (BoardScale(unit: .centimeters), 72 / 2.54, "1 cm"),
        (BoardScale(unit: .meters, ratio: 50), 72 / 0.0254 / 20, "2.5 m"),
        (BoardScale(unit: .millimeters), 100.0, "35.3 mm"), (BoardScale(unit: .points), 99.6, "100 pt"),
        (BoardScale(unit: .feet, ratio: 48), 9.0, "0.5 ft"),
        (BoardScale(unit: .meters, ratio: 0.001), 100, "0.0000353 m"),
    ])
    func lengthsReadInTheBoardsOwnUnits(scale: BoardScale, length: Double, words: String) {
        #expect(scale.text(length, locale: american) == words)
    }

    @Test func mapsHaveKilometersAndMiles() {
        #expect(BoardScale(unit: .kilometers, ratio: 100_000).text(72 / 2.54, locale: american) == "1 km")
        #expect(BoardScale(unit: .miles, ratio: 63_360).text(144, locale: american) == "2 mi")
    }

    @Test(arguments: [
        ("2", 144.0), ("2 in", 144), ("2.54cm", 72), ("25.4 MM", 72), ("1 ft 6 in", 1_296), ("1' 6\"", 1_296),
        ("1,000 pt", 1_000), ("0.5", 36), (" 3  in ", 216),
    ])
    func peopleTypeLengthsHoweverTheyLike(typed: String, points: Double) throws {
        let length = try #require(BoardScale(unit: .inches).length(typed, locale: american))
        #expect(abs(length - points) < 0.001)
    }

    @Test(arguments: ["", "  ", "wide", "2 furlongs", "-3", "0", "2 in in", "cm", "1 2 x", "nan", "1e999"])
    func whatIsNoLengthChangesNothing(typed: String) {
        #expect(BoardScale(unit: .inches).length(typed, locale: american) == nil)
    }

    @Test func aCommaIsAPointWhereItIsWrittenSo() throws {
        let scale = BoardScale(unit: .centimeters)
        #expect(abs(try #require(scale.length("2,54", locale: german)) - 72) < 0.001)
        #expect(scale.text(72, locale: german) == "2,54 cm")
    }

    @Test(arguments: BoardScale.Unit.allCases, [0.001, 1, 7, 50, 1_000, 1_000_000])
    func whatIsShownCanBeTypedBack(unit: BoardScale.Unit, ratio: Double) throws {
        let scale = BoardScale(unit: unit, ratio: ratio)
        let length = scale.gridSpacing * 12
        let again = try #require(scale.length(scale.text(length, locale: american), locale: american))
        #expect(
            abs(again - length) <= length * 0.01
                || scale.text(again, locale: american) == scale.text(length, locale: american))
    }

    @Test(arguments: BoardScale.Unit.allCases, [0.001, 0.5, 1, 3, 50, 1_250, 1_000_000])
    func thePaperIsRuledInRoundNumbersFarEnoughApart(unit: BoardScale.Unit, ratio: Double) {
        let scale = BoardScale(unit: unit, ratio: ratio)
        let spacing = scale.gridSpacing
        #expect(spacing >= 14 && spacing <= 14 * 2.51)
        let units = spacing * ratio / unit.points
        let leading = units / pow(10, log10(units * 1.000001).rounded(.down))
        #expect([1.0, 2, 5].contains { abs($0 - leading) < 0.001 }, "\(units) \(unit)")
    }

    @Test func aScaleFromAStrangeFileIsFullSize() throws {
        func read(_ json: String) throws -> BoardScale {
            try JSONDecoder().decode(BoardScale.self, from: Data(json.utf8))
        }
        #expect(try read(#"{"unit":"parsecs","ratio":0}"#) == BoardScale(unit: .points))
        #expect(try read(#"{"unit":"feet","ratio":-4}"#) == BoardScale(unit: .feet))
        #expect(try read(#"{"unit":"feet","ratio":1e300}"#).ratio == BoardScale.ratios.upperBound)
        #expect(try read("{}") == BoardScale(unit: .points))
    }

    @Test func theScaleIsSavedSharedAndUndone() async throws {
        let editor = Editor(board: Board(title: "Plan"))
        let scale = BoardScale(unit: .meters, ratio: 50)
        editor.setScale(scale)
        let url = FileManager.default.temporaryDirectory.appending(path: "\(UUID()).anycolour")
        defer { try? FileManager.default.removeItem(at: url) }
        try await BoardStore(url: url).save(editor.board)
        #expect(try await BoardStore(url: url).load().scale == scale)
        editor.undo()
        #expect(editor.board.scale == nil)
    }
}

struct MeasuringTests {
    private let editor = Editor(board: Board(title: ""))

    @Test func aTypedSizeKeepsTheTopLeftCornerAndTheProportionsIfAsked() {
        let id = editor.insert(.shape(Shape(kind: .rectangle, frame: tableBox(10, 20, 100, 50))))
        editor.setSelectionSize(width: 200, height: nil, keepingProportions: false)
        #expect(editor.item(id)?.frame == tableBox(10, 20, 200, 50))
        editor.setSelectionSize(width: nil, height: 100, keepingProportions: true)
        #expect(editor.item(id)?.frame == tableBox(10, 20, 400, 100))
        editor.undo()
        editor.undo()
        #expect(editor.item(id)?.frame == tableBox(10, 20, 100, 50))
    }

    @Test func aTurnedShapeGetsTheTypedSizeAcrossItselfNotAcrossTheBoard() {
        let id = editor.insert(.shape(Shape(kind: .rectangle, frame: tableBox(0, 0, 100, 50))))
        editor.rotate(by: .pi / 4)
        let old = editor.item(id)?.frame ?? tableBox(0, 0, 0, 0)
        editor.setSelectionSize(width: 300, height: nil, keepingProportions: false)
        let new = editor.item(id)?.frame ?? tableBox(0, 0, 0, 0)
        #expect(abs(new.height - old.height) < 0.001, "only the width was typed")
        #expect(abs(new.width - 300) < 0.001)
    }

    @Test func aLineTakesATypedLengthAndAngleUnlessItIsAttached() {
        var line = Connector(start: .init(point: Point(x: 0, y: 0)), end: .init(point: Point(x: 30, y: -40)))
        let id = editor.insert(.connector(line))
        #expect(line.length == 50 && abs(line.angle - 53.13) < 0.01)
        editor.setLine(id, length: 100, angle: nil)
        guard case .connector(let longer) = editor.item(id)?.content else { return }
        #expect(abs(longer.end.point.x - 60) < 0.001 && abs(longer.end.point.y + 80) < 0.001)
        editor.setLine(id, length: nil, angle: 90)
        guard case .connector(let upright) = editor.item(id)?.content else { return }
        #expect(abs(upright.end.point.x) < 0.001 && abs(upright.end.point.y + 100) < 0.001 && upright.angle == 90)
        line.end.item = editor.insert(.sticky(Sticky(frame: tableBox(100, 100, 50, 50))))
        let held = editor.insert(.connector(line))
        let before = editor.board
        editor.setLine(held, length: 500, angle: 0)
        #expect(editor.board == before)
    }

    @Test func whatIsTypedNeverMakesABoardThatCannotBeKept() {
        #expect(BoardScale(unit: .meters, ratio: 0.001).length("9999", locale: Locale(identifier: "en_US")) == nil)
        let id = editor.insert(
            .connector(Connector(start: .init(point: .zero), end: .init(point: Point(x: 30, y: 0)))))
        let before = editor.board
        for angle in [Double.nan, .infinity] { editor.setLine(id, length: nil, angle: angle) }
        #expect(editor.board == before)
        editor.insert(.sticky(Sticky(frame: tableBox(0, 0, 1, 900))))
        let narrow = editor.board
        editor.setSelectionSize(width: 900_000, height: nil, keepingProportions: true)
        #expect(editor.board == narrow, "it would be a thousand times as high as any board")
    }

    @Test func aLineSaysHowLongItIsAndFollowsWhenItChanges() {
        editor.setScale(BoardScale(unit: .inches))
        var line = Connector(start: .init(point: Point(x: 0, y: 0)), end: .init(point: Point(x: 144, y: 0)))
        #expect(line.caption(editor.board.scale) == nil)
        line.showsLength = true
        #expect(line.caption(editor.board.scale) == "2 in" && line.caption(nil) == "144 pt")
        line.label = "Shelf"
        #expect(line.caption(editor.board.scale) == "Shelf, 2 in")
        line.end.point.x = 72
        let item = Item(content: .connector(line))
        guard case .connector(let shown) = editor.board.captioned(item).content else { return }
        #expect(shown.label == "Shelf, 1 in" && line.label == "Shelf", "the length is not written into the label")
    }

    @Test func sizesShowWhileDrawingOnlyOnABoardWithUnits() {
        let c = CanvasController(editor: editor)
        c.tool = .shape(.rectangle)
        c.pointerDown(at: Point(x: 0, y: 0), time: 0)
        c.pointerMoved(to: Point(x: 144, y: 72), time: 0.1)
        #expect(c.measurement == nil)
        c.pointerUp(at: Point(x: 144, y: 72), time: 0.2)
        c.tool = .shape(.rectangle)
        editor.setScale(BoardScale(unit: .inches))
        c.pointerDown(at: Point(x: 0, y: 0), time: 1)
        c.pointerMoved(to: Point(x: 144, y: 72), time: 1.1)
        #expect(c.measurement == "2 × 1 in")
        c.pointerUp(at: Point(x: 144, y: 72), time: 1.2)
        #expect(c.measurement == nil)
        c.tool = .connector(arrow: false)
        c.pointerDown(at: Point(x: 300, y: 300), time: 2)
        c.pointerMoved(to: Point(x: 300, y: 228), time: 2.1)
        #expect(c.measurement == "1 in, 90°")
        c.pointerUp(at: Point(x: 300, y: 228), time: 2.2)
    }

    @Test func snappingFollowsThePaper() {
        editor.setScale(BoardScale(unit: .inches, ratio: 1))
        let spacing = editor.board.gridSpacing
        let c = CanvasController(editor: editor)
        c.snapsToGrid = true
        #expect(abs(c.snap(spacing * 3.2) - spacing * 3) < 0.001)
    }
}
