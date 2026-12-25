import Foundation
import Testing

@testable import AnyColourCore

/// Make Room by pointer, by keyboard and from its bar.
struct RoomGestureTests {
    private let r = RoomFixture()
    private var f: FrameFixture { r.f }

    // MARK: The drag itself

    @Test func whatWillMoveIsKnownBeforeAnythingDoes() {
        f.note(0, 0)
        f.note(0, 100)
        let before = r.editor.board
        r.c.tool = .room
        r.c.pointerDown(at: at(300, 75), time: 0)
        #expect(r.c.roomPlan?.boxes == [tableBox(0, 100, 50, 50)] && r.c.roomShift == 0)
        r.c.pointerUp(at: at(300, 75), time: 1)
        #expect(r.editor.board == before && r.c.roomPlan?.boxes.count == 1, "a tap only puts the line there")
        r.c.tool = .select
        #expect(r.c.roomPlan == nil)
    }

    @Test func backAtTheStartTheDirectionCanBeChosenAgain() {
        let (corner, below) = (f.note(0.1, 0.7), f.note(0.3, 100.1))
        let right = f.note(100.7, 0.1)
        r.editor.undo()
        r.editor.redo()
        let before = r.editor.board
        r.drag(at(75, 75), at(75, 200.3), at(75, 75))
        #expect(r.editor.board == before)
        r.editor.undo()
        #expect(r.editor.item(right) == nil, "it was no step to undo")
        r.editor.redo()
        r.drag(at(75, 75), at(75, 200), at(75, 75), at(175, 75))
        #expect(f.corner(corner).distance(to: at(0.1, 0.7)) < 1e-9)
        #expect(f.corner(below).distance(to: at(0.3, 100.1)) < 1e-9)
        #expect(f.corner(right).distance(to: at(200.7, 0.1)) < 1e-9)
    }

    @Test func onAGridThingsMoveFromLineToLine() {
        let below = f.note(0, 100)
        r.c.snapsToGrid = true
        r.down(47, from: 50)
        #expect(f.corner(below) == at(0, 140))
    }

    @Test func undoingInTheMiddleEndsTheDrag() {
        let below = f.note(0, 100)
        r.c.tool = .room
        r.c.pointerDown(at: at(0, 50), time: 0)
        r.c.pointerMoved(to: at(0, 150), time: 0)
        r.editor.undo()
        r.c.pointerMoved(to: at(0, 160), time: 0)
        #expect(f.corner(below) == at(0, 100) && !r.c.isDragging)
        r.c.pointerUp(at: at(0, 160), time: 1)
        #expect(f.corner(below) == at(0, 100))
    }

    // MARK: Without a pointer

    private func press(_ direction: CanvasKey.Direction, shift: Bool = false, option: Bool = false) {
        #expect(r.c.press(.arrow(direction, shift: shift, option: option), in: tableBox(0, 0, 400, 400)))
    }

    @Test func theKeyboardPlacesTheLineAndMovesThings() {
        let ids = [f.note(0, 0), f.note(0, 100), f.note(0, 200)]
        r.editor.selection = [ids[1]]
        r.c.tool = .room
        #expect(r.c.roomPlan?.nearest == ids[1] && r.c.roomPlan?.boxes.count == 2, "just before what was selected")
        press(.down)
        #expect(r.c.roomPlan?.nearest == ids[2])
        press(.up)
        press(.down, shift: true)
        press(.down, option: true)
        #expect(ids.map { f.corner($0).y } == [0, 141, 241])
        press(.up, shift: true)
        press(.up, shift: true)
        #expect(ids.map { f.corner($0).y } == [0, 61, 161])
        press(.up, shift: true)
        #expect(ids.map { f.corner($0).y } == [0, 60, 160] && r.c.roomStop == .touching)
        r.editor.undo()
        #expect(ids.map { f.corner($0).y } == [0, 61, 161])
        press(.right)
        #expect(r.c.roomLine?.way == .right)
        #expect(!r.c.press(.delete, in: nil))
        #expect(r.c.press(.enter, in: nil) && r.c.tool == .select && r.c.roomLine == nil)
    }

    @Test func thingsThatPassOthersGoOnMoving() {
        let (short, tall) = (f.note(0, 0), f.note(200, 100))
        r.c.tool = .room
        r.c.placeRoomLine(in: tableBox(0, 0, 100, 180))
        for _ in 0..<4 { r.c.makeRoom(closing: true) }
        #expect(f.corner(tall) == at(200, -60) && f.corner(short) == .zero)
        for _ in 0..<4 { r.c.makeRoom(closing: false) }
        #expect(f.corner(tall) == at(200, 100) && f.corner(short) == .zero)
    }

    @Test func aSelectedThingOnAPageMakesRoomOnThatPage() {
        let first = r.page(at: .zero)
        let note = f.note(100, 300)
        r.editor.selection = [note]
        r.c.tool = .room
        #expect(r.c.roomPage?.id == first)
        r.editor.selection = [first]
        r.c.tool = .room
        #expect(r.c.roomPage == nil && r.c.roomPlan?.boxes == [PaperSize.a4.rect(sideways: false)])
    }
}
