import Foundation
import Testing

@testable import AnyColourCore

/// Millimetres in points, printed at full size.
private let mm = 72 / 25.4

/// Drawing with the compass, and what stays out of the board.
extension GeometryToolTests {
    /// The radius typed, and what it must be on the board.
    @Test(arguments: [(1.0, "50 mm", 50.0), (50, "2.5 m", 50), (50, "50 mm", 1)])
    func aCompassDrawsACircleOfTheRadiusTyped(ratio: Double, typed: String, millimeters: Double) throws {
        c.editor.setScale(BoardScale(unit: .millimeters, ratio: ratio))
        lay(.compass, turned: 0)
        let length = try #require(c.measuringScale.length(typed, locale: Locale(identifier: "en_US")))
        c.setCompassRadius(length)
        let steps = c.editor.board
        c.drawCircle()
        let circle = try #require(ink.first)
        let centre = Point(x: 400, y: 400)
        #expect(circle.boardPoints.allSatisfy { abs($0.distance(to: centre) / mm - millimeters) < 0.1 })
        #expect(abs(circle.boardPoints.pathLength / mm - 2 * .pi * millimeters) < 0.1 * millimeters / 10)
        #expect(circle.boardPoints[0].distance(to: circle.boardPoints[circle.points.count - 1]) < 1e-6, "closed")
        c.editor.undo()
        #expect(c.editor.board == steps, "one step")
    }

    /// Drags the end that draws from where it is through `degrees`, a few at a time.
    private func sweep(_ degrees: Double) {
        guard let tool = c.geometry else { return }
        let grip = tool.grips(zoom: c.viewport.zoom)[0].middle
        let start = c.viewport.toView(tool.toBoard(grip, zoom: c.viewport.zoom))
        let needle = c.viewport.toView(tool.place)
        c.pointerDown(at: start, time: 0)
        for i in 1...36 {
            let angle = -degrees * Double(i) / 36 * .pi / 180
            c.pointerMoved(to: start.rotated(by: angle, around: needle), time: Double(i) / 50)
        }
        c.pointerUp(at: start.rotated(by: -degrees * .pi / 180, around: needle), time: 1)
    }

    @Test func draggingThePenEndDrawsAnArcWithThePenInHandAsOneStep() throws {
        lay(.compass, turned: 0)
        c.setCompassRadius(120)
        (c.inkColor, c.inkWidth) = (.red, 9)
        sweep(90)
        let arc = try #require(ink.first)
        #expect(arc.color == .red && arc.points[0].width == 9)
        #expect(abs(arc.boardPoints.pathLength - 60 * .pi) < 0.1)
        let ends = [arc.boardPoints[0], arc.boardPoints[arc.points.count - 1]]
        for end in [Point(x: 520, y: 400), Point(x: 400, y: 280)] {
            #expect(ends.contains { $0.distance(to: end) < 1e-6 })
        }
        #expect(abs((c.geometry?.turned ?? 0) - 90) < 1e-6 && c.liveStroke == nil && c.compassAngle == nil)
        c.editor.undo()
        #expect(c.editor.board.items.isEmpty && !c.editor.canUndo)
    }

    @Test(arguments: [357.5, 360, 500])
    func almostAllTheWayRoundIsACircle(degrees: Double) throws {
        lay(.compass, turned: 0)
        c.setCompassRadius(100)
        sweep(degrees)
        let circle = try #require(ink.first).boardPoints
        #expect(circle[0].distance(to: circle[circle.count - 1]) < 1e-6)
        #expect(abs(circle.pathLength - 200 * .pi) < 0.1)
    }

    @Test func goingBackAndForthDrawsNoMoreThanWhereItHasBeen() throws {
        lay(.compass, turned: 0)
        c.setCompassRadius(100)
        let middle = Point(x: 400, y: 400)
        let start = Point(x: 544, y: 400)
        c.pointerDown(at: start, time: 0)
        for degrees in [20.0, 45, 20, 0, -30, -45, 0] {
            c.pointerMoved(to: start.rotated(by: degrees * .pi / 180, around: middle), time: 1)
        }
        #expect(abs((c.compassAngle ?? 0) - 90) < 1e-6)
        c.pointerUp(at: start, time: 2)
        #expect(abs(try #require(ink.first).boardPoints.pathLength - 50 * .pi) < 0.1)
        sweep(0.3)
        #expect(ink.count == 1, "a tap leaves nothing")
    }

    // MARK: Not part of the board

    @Test func nothingOfTheToolsIsSavedSentOrUndone() {
        let editor = c.editor
        editor.insert(.sticky(Sticky(frame: Rect(x: 0, y: 0, width: 100, height: 100), text: "Note")))
        editor.setScale(BoardScale(unit: .centimeters))
        let (before, revision) = (editor.board, editor.revision)
        for kind in GeometryTool.Kind.allCases {
            lay(kind, turned: 33)
            c.setGeometryAngle(71)
            c.setCompassRadius(77)
            c.stepGeometry(up: true)
            c.pointerDown(at: view(60, 20), time: 0)
            c.pointerMoved(to: view(120, 90), time: 0.1)
            c.pointerUp(at: view(120, 90), time: 0.2)
        }
        // Everything saved, exported, sent to other devices and undone is made from the board.
        #expect(editor.board == before && editor.revision == revision)
        #expect(c.geometry?.kind == .compass)
        editor.undo()
        editor.undo()
        #expect(!editor.canUndo && c.geometry?.kind == .compass)
        editor.redo()
        editor.redo()
        #expect(editor.board == before)
    }

    /// A line along a tool is saved as the plain ink it is.
    @Test func aBoardDrawnWithToolsOpensAsOrdinaryInk() async throws {
        lay(.compass, turned: 0)
        c.drawCircle()
        let url = FileManager.default.temporaryDirectory.appending(path: "\(UUID()).anycolour")
        defer { try? FileManager.default.removeItem(at: url) }
        try await BoardStore(url: url).save(c.editor.board)
        let opened = try await BoardStore(url: url).load()
        #expect(opened.items.map(\.content) == c.editor.board.items.map(\.content))
        #expect(CanvasController(editor: Editor(board: opened)).geometry == nil)
    }
}
