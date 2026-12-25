import Foundation
import Testing

@testable import AnyColourCore

/// Moving and turning geometry tools by pointer and without one.
struct GeometryTouchTests {
    func lay(_ kind: GeometryTool.Kind, _ c: CanvasController) {
        c.toggleGeometry(kind, in: nil)
        c.moveGeometry(by: Point(x: 400, y: 400) - (c.geometry?.place ?? .zero))
    }

    private func drag(_ c: CanvasController, _ from: Point, _ to: Point) {
        c.pointerDown(at: from, time: 0)
        c.pointerMoved(to: to, time: 0.1)
        c.pointerUp(at: to, time: 0.2)
    }

    private func grip(_ part: GeometryTool.Part, _ c: CanvasController) throws -> Point {
        let tool = try #require(c.geometry)
        let zoom = c.viewport.zoom
        let middle = try #require(tool.grips(zoom: zoom).first { $0.part == part }?.middle)
        return c.viewport.toView(tool.toBoard(middle, zoom: zoom))
    }

    @Test(arguments: GeometryTool.Kind.allCases) func aToolIsMovedByItsBodyNotWhatIsUnderIt(kind: GeometryTool.Kind) {
        let c = CanvasController(editor: Editor(board: Board(title: "")))
        let note = c.editor.insert(.sticky(Sticky(frame: Rect(x: 300, y: 300, width: 300, height: 300))), select: false)
        lay(kind, c)
        c.viewport.zoom = 2
        // Just inside, near where its axes begin.
        drag(c, Point(x: 806, y: 788), Point(x: 846, y: 748))
        #expect(c.geometry?.place == Point(x: 420, y: 380))
        #expect(c.editor.item(note)?.frame.x == 300 && c.editor.selection.isEmpty)
    }

    @Test(arguments: [GeometryTool.Kind.setSquare45, .setSquare60, .protractor])
    func turningCatchesAtTheAnglesPeopleDraw(kind: GeometryTool.Kind) throws {
        let c = CanvasController(editor: Editor(board: Board(title: "")))
        lay(kind, c)
        for (degrees, caught) in [
            (1.2, 0.0), (14.1, 15), (31.5, 30), (43.4, 45), (61.9, 60), (88.5, 90), (52, 52), (350, 350),
        ] {
            let start = try grip(.turn, c)
            let now = try #require(c.geometry?.turned)
            drag(c, start, start.rotated(by: -(degrees - now) * .pi / 180, around: Point(x: 400, y: 400)))
            #expect(abs((c.geometry?.turned ?? -1) - caught) < 1e-6)
            #expect(c.geometry?.place == Point(x: 400, y: 400))
        }
    }

    @Test func theArmGoesToWholeDegreesAndNoFurtherThanTheBaseline() throws {
        let c = CanvasController(editor: Editor(board: Board(title: "")))
        lay(.protractor, c)
        c.setGeometryTurn(20)
        for (degrees, shown) in [(62.3, 62.0), (171, 171), (190, 180), (269, 180), (300, 0), (90, 90)] {
            let start = try grip(.arm, c)
            let end = Point(x: 604, y: 400).rotated(by: -(degrees + 20) * .pi / 180, around: Point(x: 400, y: 400))
            drag(c, start, end)
            #expect(c.geometry?.arm == shown)
        }
        c.setGeometryAngle(.nan)
        #expect(c.geometry?.arm == 90)
        c.setGeometryAngle(300)
        #expect(c.geometry?.arm == 180)
    }

    @Test(arguments: [0.5, 1, 6]) func aCompassOpensToRoundLengthsOfTheBoard(zoom: Double) throws {
        let c = CanvasController(editor: Editor(board: Board(title: "")))
        c.editor.setScale(BoardScale(unit: .centimeters, ratio: 10))
        c.viewport.zoom = zoom
        lay(.compass, c)
        c.setCompassRadius(100)
        let start = try grip(.opening, c)
        drag(c, start, start + Point(x: 57, y: 0))
        let tool = try #require(c.geometry)
        #expect(abs(tool.radius - 100 - 57 / zoom) < 5 / zoom)
        let shown = try #require(c.measuringScale.length(c.measuringScale.text(tool.radius)))
        #expect(abs(shown - tool.radius) < 1e-6, "it is as long as it says")
        #expect(c.editor.board.items.isEmpty, "opening draws nothing")
    }

    @Test func thePointerDrawsAlongAnEdgeEvenFromJustInsideTheTool() {
        let c = CanvasController(editor: Editor(board: Board(title: "")))
        lay(.protractor, c)
        c.setGeometryAngle(90)
        c.tool = .pen
        c.pointerDown(at: Point(x: 404, y: 380), time: 0)
        for y in stride(from: 370.0, through: 260, by: -10) { c.pointerMoved(to: Point(x: 405, y: y), time: 0.1) }
        c.pointerUp(at: Point(x: 405, y: 260), time: 0.2)
        #expect(c.editor.board.items.count == 1 && c.geometry?.place == Point(x: 400, y: 400))
        // Away from the arm, the pointer moves the tool even with the pen in hand.
        drag(c, Point(x: 460, y: 340), Point(x: 470, y: 340))
        #expect(c.editor.board.items.count == 1 && c.geometry?.place == Point(x: 410, y: 400))
    }

    // MARK: Choosing

    @Test func oneToolAtATimeAndNoneInTheReadingView() {
        let c = CanvasController(editor: Editor(board: Board(title: "")))
        let view = Rect(x: 100, y: 200, width: 800, height: 600)
        for kind in GeometryTool.Kind.allCases {
            c.toggleGeometry(kind, in: view)
            #expect(c.geometry?.kind == kind && view.contains(c.geometry?.place ?? .zero))
        }
        c.toggleGeometry(.compass, in: view)
        #expect(c.geometry == nil, "chosen again it goes away")
        c.toggleGeometry(.protractor, in: view)
        c.isReading = true
        #expect(c.geometry == nil)
        c.toggleGeometry(.protractor, in: view)
        #expect(c.geometry == nil)
    }

    @Test func stepsAndMovesNeedNoDragging() {
        let c = CanvasController(editor: Editor(board: Board(title: "")))
        c.stepGeometry(up: true)
        lay(.protractor, c)
        c.stepGeometry(up: true)
        #expect(c.geometry?.arm == 46)
        c.toggleGeometry(.setSquare45, in: nil)
        c.stepGeometry(up: false)
        #expect(abs((c.geometry?.turned ?? 0) - 359) < 1e-6)
        c.editor.setScale(BoardScale(unit: .millimeters))
        c.toggleGeometry(.compass, in: nil)
        c.setCompassRadius(50 * 72 / 25.4)
        c.stepGeometry(up: true)
        #expect(c.measuringScale.text(c.geometry?.radius ?? 0) == "52 mm")
        for wrong in [0.0, -4, .nan, .infinity] { c.setCompassRadius(wrong) }
        #expect(c.measuringScale.text(c.geometry?.radius ?? 0) == "52 mm")
    }
}
