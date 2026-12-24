import Foundation
import Testing

@testable import AnyColourCore

/// Two fingers move the board, whatever tool is chosen, and nothing else happens.
struct PinchTests {
    @Test func aPinchZoomsAboutItsMiddleAndLeavesNothingBehind() {
        for tool in [Tool.select, .pen, .sticky, .eraser, .shape(.star), .hand] {
            let touch = TouchReplay(tool)
            touch.down("a", at: 0, x: 300)
            touch.down("b", at: 0.05, x: 500)
            touch.move([("a", Point(x: -100, y: 0)), ("b", Point(x: 100, y: 0))], at: 0.5)
            touch.up("a", at: 0.55)
            touch.move("b", by: Point(x: 80, y: 80), at: 0.8)
            touch.up("b", at: 0.9)
            #expect(touch.zoom > 1.6 && touch.zoom < 2)
            #expect(touch.controller.viewport.toView(Point(x: 400, y: 400)).distance(to: Point(x: 400, y: 400)) < 0.01)
            #expect(touch.editor.board.items.isEmpty && !touch.editor.canUndo && touch.controller.editingItem == nil)
            #expect(touch.controller.undoNote == nil)
            #expect(touch.newRequests().contains(.pinching))
        }
    }

    @Test func pinchingPastTheEndOfTheZoomComesBackWhereItBegan() {
        let touch = TouchReplay(.hand)
        touch.controller.viewport = Viewport(origin: Point(x: 10, y: 20), zoom: 6)
        touch.down("a", "b", at: 0)
        touch.move([("a", Point(x: -200, y: 0)), ("b", Point(x: 200, y: 0))], at: 0.5)
        #expect(touch.zoom == Viewport.zoomRange.upperBound)
        touch.move([("a", Point(x: 180, y: 0)), ("b", Point(x: -180, y: 0))], at: 1)
        #expect(abs(touch.zoom - 6) < 0.6)
    }

    @Test func scrollingWithTwoFingersDoesNotZoom() {
        let touch = TouchReplay(.select)
        touch.down("a", "b", at: 0)
        // Fingers never keep quite the same distance.
        touch.move([("a", Point(x: 0, y: -300)), ("b", Point(x: 15, y: -300))], at: 0.6)
        #expect(touch.zoom == 1 && touch.origin.y > 230)
    }

    @Test func aSecondFingerTurnsAScrollIntoAPinchWithoutAJump() {
        let touch = TouchReplay(.pen)
        touch.down("a", at: 0)
        touch.move("a", by: Point(x: 0, y: -200), at: 1)
        let scrolled = touch.origin
        #expect(scrolled.y >= 180)
        touch.down("b", at: 1.1, x: 600, y: 200)
        #expect(touch.origin == scrolled)
        touch.move([("b", Point(x: 200, y: 0))], at: 1.5)
        #expect(touch.zoom > 1.5)
    }

    @Test func aLateSecondFingerDoesNotUndoADrag() {
        let touch = TouchReplay(.select)
        let note = touch.note(350, 350)
        touch.down("a", at: 0)
        touch.move("a", by: Point(x: 200, y: 0), at: 1)
        touch.down("b", at: 1.1, x: 800)
        #expect(touch.editor.item(note)?.frame.x == 550 && !touch.controller.isDragging)
    }

    @Test func pinchingBesideARestingHand() {
        let touch = TouchReplay(.pen)
        touch.down("palm", at: 0, x: 900, y: 700)
        touch.down("pencil", at: 0.2, x: 700, y: 500)
        touch.up("pencil", at: 0.6)
        // The hand stays; two fingers of the other come down.
        touch.down("a", "b", at: 2, x: 100)
        touch.move([("a", Point(x: -80, y: 0)), ("b", Point(x: 80, y: 0)), ("palm", Point(x: 5, y: 5))], at: 2.5)
        #expect(touch.zoom > 1.4)
        #expect(touch.controller.viewport.toView(Point(x: 200, y: 400)).distance(to: Point(x: 200, y: 400)) < 0.01)
    }

    @Test func aHandThatLandedAsAFingerGivesWayToTwoThatLandTogether() {
        let touch = TouchReplay(.pen)
        touch.settings.oneFingerScrolls = false
        touch.down("palm", at: 0, x: 900, y: 700)
        touch.move("palm", by: Point(x: 8, y: 0), at: 0.5)
        touch.down("a", at: 1, x: 100)
        touch.down("b", at: 1.05, x: 300)
        touch.move("a", "b", by: Point(x: 0, y: -200), at: 1.5)
        #expect(touch.origin.y >= 160 && touch.zoom == 1)
    }

    /// The board may not move under a stroke, but it may under something being dragged.
    @Test func besideThePencilOnlyADeliberatePinchCountsAndNeverDuringAStroke() {
        for (tool, moves) in [(Tool.pen, false), (.eraser, true)] {
            let touch = TouchReplay(tool)
            touch.down("pencil", at: 0, x: 900, y: 500)
            touch.down("a", "b", at: 0.5, x: 100)
            touch.move("a", "b", by: Point(x: 60, y: 0), at: 0.8)
            #expect(touch.origin == .zero, "a hand sliding along")
            touch.move([("a", Point(x: -100, y: 0)), ("b", Point(x: 100, y: 0))], at: 1.2)
            #expect((touch.zoom > 1.3) == moves)
            touch.up("pencil", at: 1.3)
            touch.move([("a", Point(x: -40, y: 0)), ("b", Point(x: 40, y: 0))], at: 1.6)
            #expect(touch.zoom > 1)
        }
    }

    @Test func justAfterThePencilBothFingersMustMove() {
        let touch = TouchReplay(.pen)
        touch.down("pencil", at: 0)
        touch.up("pencil", at: 0.2)
        touch.down("a", "b", at: 0.4)
        touch.move("a", by: Point(x: 0, y: 12), at: 0.5)
        #expect(touch.origin == .zero)
        touch.move("a", "b", by: Point(x: 0, y: -200), at: 1)
        #expect(touch.origin.y > 150)
    }

    @Test func scrollingWhileTypingIsPutBackWithoutLosingTheWords() throws {
        let touch = TouchReplay(.select)
        let note = touch.note(350, 350)
        touch.controller.doubleClick(at: Point(x: 400, y: 400))
        let typing = try #require(touch.controller.typing)
        typing.edited("Hello", caret: 5)
        touch.down("palm", "heel", at: 1, x: 600, y: 700)
        touch.move("palm", "heel", by: Point(x: 0, y: 30), at: 1.2)
        #expect(touch.origin != .zero)
        touch.down("pencil", at: 1.3, x: 900, y: 100)
        #expect(touch.origin == .zero)
        touch.up("pencil", at: 1.4)
        touch.controller.editingItem = nil
        guard case .sticky(let sticky) = touch.editor.item(note)?.content else {
            Issue.record("the note is gone")
            return
        }
        #expect(sticky.text == "Hello")
    }

    @Test func fingerInkStopsForASecondFingerButNotOneThatComesLate() {
        let touch = TouchReplay(.pen)
        touch.settings.fingerDraws = true
        touch.down("a", at: 0)
        #expect(touch.newRequests() == [.showPens])
        touch.down("b", at: 0.1, x: 700)
        #expect(touch.newRequests().contains(.dropFingerInk))
        touch.up("a", "b", at: 1)
        _ = touch.newRequests()

        touch.down("a", at: 2)
        touch.move("a", by: Point(x: 300, y: 0), at: 3)
        touch.down("hand", at: 3.1, y: 700)
        touch.move("a", "hand", by: Point(x: 50, y: 0), at: 3.3)
        #expect(!touch.newRequests().contains(.dropFingerInk) && touch.origin == .zero)
    }

    @Test func aHandIsKeptFromDrawingButThePencilIsNeverStopped() {
        let touch = TouchReplay(.pen)
        touch.settings.fingerDraws = true
        touch.down("palm", at: 0, radius: 60)
        #expect(touch.newRequests() == [.dropFingerInk])
        touch.down("pencil", at: 0.3)
        touch.down("heel", at: 0.4, x: 700, radius: 60)
        touch.down("a", "b", at: 1, x: 100)
        touch.move([("a", Point(x: -90, y: 0)), ("b", Point(x: 90, y: 0))], at: 1.5)
        #expect(!touch.newRequests().contains(.dropFingerInk))
    }
}
