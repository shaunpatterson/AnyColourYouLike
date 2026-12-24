import Foundation
import Testing

@testable import AnyColourCore

struct TouchRoutingTests {
    private func routing(
        _ tool: Tool, pencilDraws: Bool = true, fingerDraws: Bool = true, oneFingerScrolls: Bool = true,
        editingText: Bool = false
    ) -> TouchRouting {
        TouchRouting(
            tool: tool, pencilDraws: pencilDraws, fingerDraws: fingerDraws, oneFingerScrolls: oneFingerScrolls,
            editingText: editingText)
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

    private func stroke(_ points: [(Double, Double)], at time: Double = 0) -> Stroke {
        Stroke(
            inkType: "com.apple.ink.pen", color: .black, createdAt: time, randomSeed: 0,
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

    @Test(arguments: [Tool.select, .hand])
    func aTapThatWritingFollowsWasADot(tool: Tool) {
        let other = editor.insert(.sticky(Sticky(frame: Rect(x: 900, y: 0, width: 50, height: 50))), select: false)
        let id = note(selected: false)
        controller.tool = tool
        editor.selection = [other]
        controller.finishPencil(stroke([(120, 200)], at: 10), heldStill: false)
        #expect(editor.selection == [id] && strokeCount == 0)
        // The first letter after the bullet.
        controller.finishPencil(stroke([(140, 190), (140, 210)], at: 10.8), heldStill: false)
        #expect(strokeCount == 2 && editor.selection == [other] && controller.tool == tool)
        // And on it goes: a full stop.
        controller.finishPencil(stroke([(150, 210)], at: 11.5), heldStill: false)
        #expect(strokeCount == 3)
    }

    @Test func aTapMeantToSelectStaysOne() {
        // Too late, too far away, or held.
        for (tap, held, next, place) in [
            (10.0, false, 12.0, 140.0), (20, false, 20.5, 260), (30, true, 30.5, 140),
        ] {
            let id = note(selected: false)
            controller.finishPencil(stroke([(120, 200)], at: tap), heldStill: held)
            #expect(editor.selection == [id])
            let before = strokeCount
            controller.finishPencil(stroke([(place, 190), (place, 210)], at: next), heldStill: false)
            #expect(strokeCount == before + 1 && editor.selection == [id])
            editor.selectAll()
            editor.delete()
        }
        // A change of tool in between ends it too.
        _ = note(selected: false)
        controller.finishPencil(stroke([(120, 200)], at: 50), heldStill: false)
        controller.tool = .pen
        controller.finishPencil(stroke([(140, 190), (140, 210)], at: 50.5), heldStill: false)
        #expect(strokeCount == 1)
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
        controller.pencilDoubleTap(at: Point(x: 600, y: 600), time: 0)
        #expect(controller.editingItem == nil && editor.board.items.count == 1)
        controller.pencilDoubleTap(at: Point(x: 200, y: 200), time: 0)
        #expect(controller.editingItem == id)
        // The second dot arrives after the note has opened.
        controller.finishPencil(stroke([(200, 200)]), heldStill: false)
        #expect(controller.editingItem == id && editor.board.items.count == 1)
        controller.perform(.switchEraser, previous: nil)
        #expect(controller.tool == .select, "a squeeze does not interrupt typing")
    }

    private var strokeCount: Int {
        editor.board.items.reduce(0) { count, item in
            if case .ink(let strokes) = item.content { count + strokes.count } else { count }
        }
    }

    /// The stem of an "i" in the middle of a note, finished at about `time`.
    private func writeStem(at time: Double) {
        controller.finishPencil(stroke([(200, 180), (200, 195), (200, 210)], at: time), heldStill: false)
    }

    @Test(arguments: [Tool.select, .hand])
    func dottingAnIOnANoteDraws(tool: Tool) {
        _ = note(selected: false)
        controller.tool = tool
        writeStem(at: 100)
        controller.finishPencil(stroke([(200, 165)], at: 100.6), heldStill: false)
        #expect(strokeCount == 2 && editor.selection.isEmpty && controller.tool == tool)
        // A full stop, timed from the dot.
        controller.finishPencil(stroke([(215, 210)], at: 101.9), heldStill: false)
        #expect(strokeCount == 3)
    }

    @Test func aDotReachesBackOverTheWholeWord() {
        _ = note(selected: true)
        for i in 0..<6 {
            let x = 120 + Double(i) * 30
            controller.finishPencil(stroke([(x, 200), (x + 15, 215)], at: 100 + Double(i)), heldStill: false)
        }
        controller.finishPencil(stroke([(120, 180)], at: 105.8), heldStill: false)
        #expect(strokeCount == 7)
    }

    @Test func twoDotsWhileWritingDoNotOpenTheNote() {
        _ = note(selected: false)
        writeStem(at: 100)
        controller.finishPencil(stroke([(195, 165)], at: 100.5), heldStill: false)
        controller.pencilDoubleTap(at: Point(x: 205, y: 165), time: 100.8)
        controller.finishPencil(stroke([(205, 165)], at: 100.75), heldStill: false)
        #expect(strokeCount == 3 && controller.editingItem == nil && editor.selection.isEmpty)
    }

    @Test(arguments: [(200.0, 165.0, 102.0, false), (120, 120, 100.5, false), (200, 165, 100.5, true)])
    func laterFartherOrHeldTapsStillSelect(x: Double, y: Double, time: Double, held: Bool) {
        let id = note(selected: false)
        writeStem(at: 100)
        controller.finishPencil(stroke([(x, y)], at: time), heldStill: held)
        #expect(editor.selection == [id] && strokeCount == 1)
    }

    @Test func aTapSelectsAfterChangingToolOrScratchingOut() {
        let id = note(selected: false)
        writeStem(at: 100)
        controller.tool = .pen
        controller.tool = .select
        controller.finishPencil(stroke([(200, 165)], at: 100.5), heldStill: false)
        #expect(editor.selection == [id] && strokeCount == 1)

        controller.tool = .hand
        let zigzag = (0...16).map { (180 + Double($0) * 3, $0.isMultiple(of: 2) ? 170.0 : 220.0) }
        controller.finishPencil(stroke(zigzag, at: 110), heldStill: false)
        #expect(strokeCount == 0, "scratched out")
        controller.finishPencil(stroke([(200, 190)], at: 110.6), heldStill: false)
        #expect(editor.selection == [id] && strokeCount == 0)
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
