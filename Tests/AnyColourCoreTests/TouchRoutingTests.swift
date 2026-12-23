import Foundation
import Testing

@testable import AnyColourCore

struct TouchRoutingTests {
    private func routing(
        _ tool: Tool, pencilDraws: Bool = true, fingerDraws: Bool = true, editingText: Bool = false
    ) -> TouchRouting {
        TouchRouting(tool: tool, pencilDraws: pencilDraws, fingerDraws: fingerDraws, editingText: editingText)
    }

    @Test(arguments: [Tool.select, .hand, .pen])
    func thePencilDrawsWithoutChoosingDrawFirst(tool: Tool) {
        #expect(routing(tool).role(pencil: true, onHandle: false) == .ink)
    }

    @Test(arguments: [
        Tool.eraser, .lasso, .laser, .shape(.star), .sticky, .text, .connector(arrow: true),
    ])
    func thePencilUsesAToolThatWasPicked(tool: Tool) {
        #expect(routing(tool).role(pencil: true, onHandle: false) == .tool)
    }

    @Test func thePencilDragsHandlesAndEndsTyping() {
        #expect(routing(.select).role(pencil: true, onHandle: true) == .tool)
        #expect(routing(.select, editingText: true).role(pencil: true, onHandle: false) == .tool)
    }

    @Test func turnedOffThePencilActsLikeAFinger() {
        #expect(routing(.select, pencilDraws: false).role(pencil: true, onHandle: false) == .tool)
        #expect(routing(.pen, pencilDraws: false).role(pencil: true, onHandle: false) == .ink)
    }

    @Test func fingersKeepSelectingAndScrolling() {
        #expect(routing(.select).role(pencil: false, onHandle: false) == .tool)
        #expect(routing(.hand).role(pencil: false, onHandle: false) == .tool)
        #expect(routing(.pen).role(pencil: false, onHandle: false) == .ink)
        #expect(routing(.pen, fingerDraws: false).role(pencil: false, onHandle: false) == .pan)
    }

    @Test func pencilGesturesSwitchBackAndForth() {
        #expect(PencilGesture.switchEraser.tool(from: .select, previous: nil) == .eraser)
        #expect(PencilGesture.switchEraser.tool(from: .eraser, previous: .select) == .select)
        #expect(PencilGesture.switchPrevious.tool(from: .pen, previous: .lasso) == .lasso)
        #expect(PencilGesture.showPalette.tool(from: .select, previous: nil) == .pen)
        #expect(PencilGesture.showPalette.tool(from: .pen, previous: .eraser) == nil)
        #expect(PencilGesture.ignore.tool(from: .select, previous: .pen) == nil)
    }
}

struct PencilOnTheBoardTests {
    private let controller = CanvasController(editor: Editor(board: Board(title: "b")))
    private var editor: Editor { controller.editor }

    private func stroke(_ points: [(Double, Double)]) -> Stroke {
        Stroke(
            inkType: "com.apple.ink.pen", color: .black, createdAt: 0, randomSeed: 0,
            points: points.enumerated().map { i, p in
                StrokePoint(
                    x: p.0, y: p.1, timeOffset: Double(i) / 60, width: 4, height: 4, opacity: 1, force: 1,
                    azimuth: 0, altitude: 1, secondaryScale: 1, threshold: 0)
            })
    }

    private func note(selected: Bool) -> UUID {
        editor.insert(.sticky(Sticky(frame: Rect(x: 100, y: 100, width: 200, height: 200))), select: selected)
    }

    @Test func aTapSelectsAndAStrokeOverTheSameItemDraws() {
        let id = note(selected: false)
        controller.tool = .hand
        controller.finishPencil(stroke([(200, 200), (201, 201)]), heldStill: false)
        #expect(editor.selection == [id] && controller.tool == .select)
        #expect(editor.board.items.count == 1, "the tap left no dot")

        controller.finishPencil(stroke([(150, 200), (200, 210), (250, 200)]), heldStill: false)
        #expect(editor.board.items.count == 2, "writing on a note")
    }

    @Test func aTapOnEmptyCanvasDeselectsAndThenMakesADot() {
        _ = note(selected: true)
        let dot = stroke([(600, 600)])
        controller.finishPencil(dot, heldStill: false)
        #expect(editor.selection.isEmpty && editor.board.items.count == 1)
        controller.finishPencil(dot, heldStill: false)
        #expect(editor.board.items.count == 2)
    }

    @Test func tappingIsJudgedOnScreenNotOnTheBoard() {
        _ = note(selected: false)
        controller.viewport.zoom = 8
        // Four board units are 32 points of screen: a small mark drawn zoomed in, not a tap.
        controller.finishPencil(stroke([(200, 200), (204, 200)]), heldStill: false)
        #expect(editor.selection.isEmpty && editor.board.items.count == 2)
    }

    @Test func theDrawToolAlwaysLeavesInk() {
        _ = note(selected: false)
        controller.tool = .pen
        controller.finishPencil(stroke([(200, 200)]), heldStill: false)
        #expect(editor.board.items.count == 2)
    }

    @Test func twoTapsOpenAnItemButNeverAddATextBox() {
        let id = note(selected: false)
        controller.pencilDoubleTap(at: Point(x: 600, y: 600))
        #expect(controller.editingItem == nil && editor.board.items.count == 1)
        controller.pencilDoubleTap(at: Point(x: 200, y: 200))
        #expect(controller.editingItem == id)
        // The second dot arrives after the note has opened.
        controller.finishPencil(stroke([(200, 200)]), heldStill: false)
        #expect(controller.editingItem == id && editor.board.items.count == 1)
        controller.perform(.switchEraser, previous: nil)
        #expect(controller.tool == .select, "a squeeze does not interrupt typing")
    }

    /// Everywhere the Pencil is kept from drawing, pressing really does take hold of something.
    @Test func handlesAreWhereDraggingChangesTheSelection() {
        let id = note(selected: true)
        for grip in [Point(x: 200, y: 72), Point(x: 100, y: 100), Point(x: 300, y: 200)] {
            #expect(controller.isOnHandle(grip))
            let before = editor.board
            controller.pointerDown(at: grip, time: 0)
            controller.pointerMoved(to: grip + Point(x: 40, y: 40), time: 1)
            controller.pointerUp(at: grip + Point(x: 40, y: 40), time: 2)
            #expect(editor.board != before)
            editor.undo()
            editor.select(id)
        }
        #expect(!controller.isOnHandle(Point(x: 200, y: 200)), "the middle of a selected note can be written on")
        editor.setLocked(true)
        #expect(!controller.isOnHandle(Point(x: 100, y: 100)))

        editor.insert(
            .connector(Connector(start: .init(point: Point(x: 500, y: 500)), end: .init(point: Point(x: 700, y: 500)))))
        #expect(controller.isOnHandle(Point(x: 700, y: 500)))
        #expect(!controller.isOnHandle(Point(x: 600, y: 472)), "a line has no rotation handle")
    }
}
