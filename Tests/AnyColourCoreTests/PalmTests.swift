import Foundation
import Testing

@testable import AnyColourCore

/// Writing with a hand on the screen: the board must not move, and the Pencil must not stop.
struct PalmTests {
    @Test func aPalmThatLandsBeforeThePencilHasItsScrollPutBack() {
        let touch = TouchReplay(.pen)
        touch.controller.viewport.origin = Point(x: 50, y: 60)
        touch.down("palm", at: 0)
        touch.move("palm", by: Point(x: 12, y: -70), at: 0.3)
        #expect(touch.origin != Point(x: 50, y: 60), "until then it looks like scrolling")
        touch.down("pencil", at: 0.4)
        #expect(touch.origin == Point(x: 50, y: 60))
        #expect(touch.newRequests().contains(.showPens))
        // The hand slides along as it writes.
        touch.move([("palm", Point(x: 200, y: 20)), ("pencil", Point(x: 200, y: 0))], at: 1.4)
        touch.up("pencil", at: 1.5)
        touch.move("palm", by: Point(x: 200, y: 20), at: 3)
        touch.up("palm", at: 3.1)
        #expect(touch.origin == Point(x: 50, y: 60))
    }

    @Test func aHandThatRestedWhileThinkingHasItsDriftPutBackToo() {
        let touch = TouchReplay(.pen)
        touch.down("palm", at: 0)
        touch.move("palm", by: Point(x: 0, y: 30), at: 8)
        touch.down("pencil", at: 9)
        #expect(touch.origin == .zero)
    }

    @Test func aLongScrollIsKeptWhenThePencilLands() {
        let touch = TouchReplay(.pen)
        touch.down("finger", at: 0)
        touch.move("finger", by: Point(x: 0, y: -900), at: 2)
        let scrolled = touch.origin
        touch.down("pencil", at: 2.1)
        #expect(touch.origin == scrolled && scrolled.y > 800)
    }

    @Test func aFinishedScrollIsKept() {
        let touch = TouchReplay(.pen)
        touch.down("finger", at: 0)
        touch.move("finger", by: Point(x: 0, y: -200), at: 0.2)
        touch.up("finger", at: 0.25)
        let scrolled = touch.origin
        touch.down("pencil", at: 0.4)
        #expect(touch.origin == scrolled && scrolled.y >= 160)
    }

    /// With Select chosen a hand would otherwise move, select or erase things.
    @Test func aPalmPutsBackWhatItMovedAndDeselected() {
        let touch = TouchReplay(.select)
        let under = touch.note(350, 350)
        let other = touch.note(900, 0)
        touch.editor.select(other)
        let before = touch.editor.board
        touch.down("palm", at: 0)
        touch.move("palm", by: Point(x: 60, y: 60), at: 0.4)
        #expect(touch.editor.board != before && touch.editor.selection == [under])
        touch.down("pencil", at: 0.5)
        #expect(touch.editor.board == before && touch.editor.selection == [other])
        #expect(!touch.controller.isDragging)
        touch.editor.undo()
        #expect(touch.editor.board.items.count == 1, "undo is about the note, not about the hand")
    }

    @Test func aPalmPutsBackWhatItErased() {
        let touch = TouchReplay(.eraser)
        touch.editor.addStroke(line(from: 380, to: 420))
        touch.down("palm", at: 0)
        touch.wait(until: 0.2)
        #expect(touch.editor.board.items.isEmpty)
        touch.down("pencil", at: 0.3, x: 900, y: 900)
        #expect(touch.editor.board.items.count == 1)
    }

    @Test func thePencilKeepsErasingWhenAHandJoinsIt() {
        let touch = TouchReplay(.eraser)
        touch.editor.addStroke(line(from: 480, to: 520))
        touch.down("pencil", at: 0)
        touch.move("pencil", by: Point(x: 40, y: 0), at: 0.2)
        touch.down("palm", "heel", at: 0.3, x: 500, y: 600)
        touch.move([("palm", Point(x: 60, y: 0)), ("pencil", Point(x: 60, y: 0))], at: 0.8)
        #expect(touch.editor.board.items.isEmpty, "reached after the hand landed")
        touch.up("palm", "heel", at: 0.9)
        #expect(touch.controller.isDragging)
        touch.up("pencil", at: 1)
        touch.editor.undo()
        #expect(touch.editor.board.items.count == 1, "one stroke of the eraser is one step")
    }

    @Test(arguments: [Tool.pen, .select, .eraser, .sticky])
    func aHandDoesNothingWhileThePencilIsDownOrJustAfter(tool: Tool) {
        let touch = TouchReplay(tool)
        // The Pencil draws with Select too; with the rest it uses the tool, on nothing here.
        touch.down("pencil", at: 0, x: 200, y: 200)
        let before = touch.editor.board
        touch.down("palm", at: 0.1, x: 350, y: 350)
        touch.move("palm", by: Point(x: 80, y: 80), at: 0.5)
        touch.cancel("pencil", at: 0.6)
        let after = touch.editor.board
        #expect(tool == .sticky || after == before)
        touch.move("palm", by: Point(x: 80, y: 80), at: 1.5)
        touch.up("palm", at: 1.6)
        touch.down("pencil", at: 2, x: 200, y: 200)
        touch.cancel("pencil", at: 2.1)
        let settled = touch.editor.board
        // Between two words.
        touch.down("palm", at: 2.4)
        touch.move("palm", by: Point(x: 0, y: 90), at: 3.4)
        touch.up("palm", at: 3.5)
        #expect(touch.editor.board == settled && touch.origin == .zero && touch.controller.undoNote == nil)
    }

    @Test func aFingerWorksAgainOnceTheHandHasGone() {
        let touch = TouchReplay(.pen)
        touch.down("pencil", at: 0)
        touch.up("pencil", at: 0.2)
        touch.down("finger", at: 1)
        touch.move("finger", by: Point(x: 0, y: -100), at: 1.3)
        #expect(touch.origin.y >= 80)
    }

    @Test func twoPalmsMoveNothing() {
        let touch = TouchReplay(.pen)
        // One hand down in two places, which widen, and then the other hand.
        touch.down("palm", "heel", at: 0)
        touch.move([("palm", Point(x: 3, y: 2))], at: 0.1, radius: 60)
        touch.move("heel", by: Point(x: 30, y: 30), at: 0.3)
        touch.down("other", at: 0.5, x: 900, y: 700, radius: 80)
        touch.down("knuckle", at: 0.55, x: 990, y: 700)
        touch.move("other", "knuckle", "palm", "heel", by: Point(x: 0, y: 60), at: 1)
        #expect(touch.origin == .zero && touch.zoom == 1)
        touch.down("pencil", at: 1.1)
        #expect(touch.controller.pencilIsInking)
    }

    @Test func aWideContactIsAHandEvenBeforeThePencilIsUsed() {
        let touch = TouchReplay(.select)
        let note = touch.note(350, 350)
        touch.down("palm", at: 0, radius: 50)
        touch.move("palm", by: Point(x: 100, y: 0), at: 0.5)
        touch.up("palm", at: 0.6)
        #expect(touch.editor.selection.isEmpty && touch.editor.item(note)?.frame.x == 350)
        // One that starts narrow gives back what it had begun.
        touch.down("palm", at: 2)
        touch.move("palm", by: Point(x: 30, y: 0), at: 2.2)
        #expect(touch.editor.item(note)?.frame.x != 350)
        touch.move("palm", by: Point(x: 1, y: 0), at: 2.3, radius: 60)
        #expect(touch.editor.selection.isEmpty && touch.editor.item(note)?.frame.x == 350)
    }

    @Test func aThumbPressedFlatDoesNotLoseALongDrag() {
        let touch = TouchReplay(.select)
        let note = touch.note(350, 350)
        touch.down("thumb", at: 0)
        touch.move("thumb", by: Point(x: 200, y: 0), at: 1)
        touch.move("thumb", by: Point(x: 100, y: 0), at: 1.5, radius: 50)
        touch.up("thumb", at: 1.6)
        #expect(touch.editor.item(note)?.frame.x == 650)
    }

    @Test func dottingAnIWhileAHandRests() {
        let touch = TouchReplay(.select)
        let note = touch.note(350, 350)
        touch.down("palm", at: 0, x: 500, y: 500)
        touch.down("pencil", at: 0.2)
        touch.move("pencil", by: Point(x: 0, y: 40), at: 0.4)
        touch.up("pencil", at: 0.45)
        touch.controller.finishPencil(line(from: 400, to: 401, y: 390, height: 40, at: 100), heldStill: false)
        _ = touch.newRequests()
        // Two dots, as over "ö", quick enough to be a double tap.
        for (time, x, taps) in [(0.7, 398.0, 1), (0.85, 404, 2)] {
            touch.down("pencil", at: time, x: x, y: 380)
            #expect(touch.newRequests().contains(.showPens) && touch.controller.pencilIsInking)
            touch.up("pencil", at: time + 0.05, taps: taps)
            touch.controller.finishPencil(line(from: x, to: x, y: 380, at: 100 + time), heldStill: false)
        }
        let drawn = touch.editor.board.items.reduce(0) { count, item in
            if case .ink(let strokes) = item.content { count + strokes.count } else { count }
        }
        #expect(drawn == 3 && touch.editor.selection.isEmpty && touch.origin == .zero)
        #expect(touch.editor.item(note) != nil)
    }

    @Test func aPencilDoubleTapOpensANoteBesideARestingHand() {
        let touch = TouchReplay(.select)
        let note = touch.note(350, 350)
        touch.down("palm", at: 0, x: 600, y: 600, radius: 70)
        touch.down("pencil", at: 1)
        touch.up("pencil", at: 1.05)
        touch.down("pencil", at: 1.2)
        touch.up("pencil", at: 1.25, taps: 2)
        #expect(touch.controller.editingItem == note)
    }

    @Test func aRestingTipAsksForAShapeWhateverTheHandDoes() {
        let touch = TouchReplay(.pen)
        touch.down("palm", at: 0)
        touch.down("pencil", at: 0.2)
        touch.move("pencil", by: Point(x: 300, y: 0), at: 0.8)
        // The hand rolls a little; the tip only trembles.
        touch.move([("palm", Point(x: 25, y: 5)), ("pencil", Point(x: 1, y: 1))], at: 1.5)
        #expect(touch.controller.strokeWasHeld(at: 1.5), "asked before the touch has ended")
        touch.up("pencil", at: 1.5)
        #expect(touch.controller.strokeWasHeld(at: 9))
        // The hand has not lifted, and the next stroke is a quick one.
        touch.down("pencil", at: 2)
        touch.move("pencil", by: Point(x: 300, y: 0), at: 2.8)
        touch.up("pencil", at: 2.85)
        #expect(!touch.controller.strokeWasHeld(at: 9))
    }
}

/// A finger as well as the Pencil: what each may do.
struct OneFingerTests {
    @Test func oneFingerStopsScrollingOnlyWhenTurnedOff() {
        for allowed in [true, false] {
            let touch = TouchReplay(.pen)
            touch.settings.oneFingerScrolls = allowed
            touch.down("finger", at: 0)
            touch.move("finger", by: Point(x: 0, y: -100), at: 0.5)
            touch.up("finger", at: 0.6)
            #expect(touch.origin.y == (allowed ? 80 : 0), "less what told it from a tap")
            touch.down("a", "b", at: 1)
            touch.move("a", "b", by: Point(x: 0, y: -100), at: 1.5)
            #expect(touch.origin.y >= 80)
        }
    }

    @Test func aMouseScrollsWhateverFingersMayDo() {
        let touch = TouchReplay(.pen)
        touch.settings.oneFingerScrolls = false
        touch.down("pencil", at: 0)
        touch.up("pencil", at: 0.1)
        touch.down("mouse", at: 0.2)
        touch.move("mouse", by: Point(x: 0, y: -100), at: 0.5)
        #expect(touch.origin.y >= 80)
    }

    @Test func thePanToolStillPansWithOneFinger() {
        let touch = TouchReplay(.hand)
        touch.settings.oneFingerScrolls = false
        touch.down("finger", at: 0)
        touch.move("finger", by: Point(x: -100, y: 0), at: 0.5)
        #expect(touch.origin.x == 100)
    }

    @Test func aTapWaitsForNothingAndADoubleTapOpens() {
        let touch = TouchReplay(.select)
        let note = touch.note(350, 350)
        touch.down("finger", at: 0)
        #expect(touch.editor.selection.isEmpty)
        touch.up("finger", at: 0.05)
        #expect(touch.editor.selection == [note] && touch.newRequests() == [.takeFocus])
        touch.down("finger", at: 0.2)
        touch.up("finger", at: 0.25, taps: 2)
        #expect(touch.controller.editingItem == note)
    }

    @Test func aFingerThatHoldsStillTakesHoldByItself() {
        let touch = TouchReplay(.select)
        let note = touch.note(350, 350)
        touch.down("finger", at: 0)
        #expect(touch.controller.wakeTouches(at: 0.05).isEmpty && !touch.controller.isDragging)
        touch.wait(until: 0.2)
        #expect(touch.editor.selection == [note] && touch.controller.isDragging)
    }

    @Test func whatTheSystemTakesAwayAtOnceIsPutBack() {
        let touch = TouchReplay(.select)
        let note = touch.note(350, 350)
        touch.down("finger", at: 0)
        touch.move("finger", by: Point(x: 50, y: 0), at: 0.3)
        touch.cancel("finger", at: 0.4)
        #expect(touch.editor.item(note)?.frame.x == 350)
        touch.down("finger", at: 1)
        touch.move("finger", by: Point(x: 300, y: 0), at: 2)
        touch.cancel("finger", at: 2.1)
        #expect(touch.editor.item(note)?.frame.x == 650, "a long drag is not lost to a notification")
        #expect(!touch.controller.isDragging)
    }
}

/// A level stroke, or an upright one when `height` is given.
private func line(
    from start: Double, to end: Double, y: Double = 400, height: Double = 0, at time: Double = 0
) -> Stroke {
    Stroke(
        inkType: "com.apple.ink.pen", color: .black, createdAt: time, randomSeed: 0,
        points: (0...4).map { i in
            let part = Double(i) / 4
            return StrokePoint(
                x: start + (end - start) * part, y: y + height * part, timeOffset: part / 20, width: 4, height: 4,
                opacity: 1, force: 1, azimuth: 0, altitude: 1, secondaryScale: 1, threshold: 0)
        })
}
