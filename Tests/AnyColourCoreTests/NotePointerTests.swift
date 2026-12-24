import Foundation
import Testing

@testable import AnyColourCore

/// Taking hold of a note and of what is written on it.
@Suite struct NotePointerTests {
    private let f = NoteFixture()
    private let controller: CanvasController
    private let word: UUID

    init() {
        word = f.write(40, 50, to: 100, 50)
        controller = CanvasController(editor: f.editor)
    }

    private func tap(_ x: Double, _ y: Double) {
        controller.pointerDown(at: Point(x: x, y: y), time: 0)
        controller.pointerUp(at: Point(x: x, y: y), time: 0.1)
    }

    private func drag(_ x: Double, _ y: Double, by dx: Double, _ dy: Double) {
        controller.pointerDown(at: Point(x: x, y: y), time: 0)
        for i in 1...5 {
            controller.pointerMoved(to: Point(x: x + dx * Double(i) / 5, y: y + dy * Double(i) / 5), time: Double(i))
        }
        controller.pointerUp(at: Point(x: x + dx, y: y + dy), time: 6)
    }

    @Test func oneTapPicksTheNoteAndASecondTheWriting() {
        tap(70, 50)
        #expect(f.editor.selection == [f.note])
        tap(70, 50)
        #expect(f.editor.selection == [word])
        tap(70, 50)
        #expect(f.editor.selection == [word], "it stays in hand")
        tap(70, 150)
        #expect(f.editor.selection == [f.note])
        tap(70, 150)
        #expect(f.editor.selection == [f.note], "there is no writing there")
        controller.doubleClick(at: Point(x: 70, y: 50))
        #expect(f.editor.selection == [word] && controller.editingItem == nil)
        controller.doubleClick(at: Point(x: 70, y: 150))
        #expect(controller.editingItem == f.note)
    }

    @Test func aTapWithThePencilDoesTheSame() {
        func pencil() { controller.finishPencil(inkLine(70, 50, to: 70, 50), heldStill: false) }
        pencil()
        #expect(f.editor.selection == [f.note])
        pencil()
        #expect(f.editor.selection == [word] && f.editor.board.items.count == 2)
        // The second tap of a pair arrives after the pair has been seen.
        controller.pencilDoubleTap(at: Point(x: 70, y: 50), time: 9_999)
        pencil()
        #expect(f.editor.selection == [word])
    }

    @Test func dragsMoveWhatIsPicked() {
        controller.snapsToItems = false
        drag(70, 50, by: 300, 0)
        #expect(f.start(word) == Point(x: 340, y: 50) && f.editor.selection == [f.note], "the note, by its writing")
        drag(370, 50, by: 0, 10)
        #expect(f.start(word) == Point(x: 340, y: 60) && f.editor.selection == [f.note], "again, and it was no tap")
        // Between the handles, which are close together on something as small as this.
        tap(355, 60)
        controller.pointerDown(at: Point(x: 355, y: 60), time: 0)
        controller.pointerMoved(to: Point(x: 365, y: 60), time: 1)
        #expect(controller.dropFrames == [f.note])
        controller.pointerMoved(to: Point(x: 355, y: 300), time: 2)
        #expect(controller.dropFrames.isEmpty)
        controller.pointerUp(at: Point(x: 355, y: 300), time: 3)
        #expect(f.home(word) == nil && f.editor.item(f.note)?.frame.x == 300)
        f.editor.undo()
        #expect(f.home(word) == f.note && f.start(word) == Point(x: 340, y: 60))
    }

    @Test func aBoxAroundItPicksTheNoteAndSoDoesALoop() {
        drag(-10, -10, by: 220, 220)
        #expect(f.editor.selection == [f.note])
        controller.tool = .lasso
        f.editor.select(inside: [(-9, -9), (209, -9), (209, 209), (-9, 209)].map { Point(x: $0.0, y: $0.1) })
        #expect(f.editor.selection == [f.note])
        f.editor.select(inside: [(30, 40), (110, 40), (110, 60), (30, 60)].map { Point(x: $0.0, y: $0.1) })
        #expect(f.editor.selection == [word], "a loop round the words alone")
    }

    @Test func theWritingOnALockedNoteAndInAGroupCanBePicked() {
        f.editor.selection = [f.note]
        f.editor.setLocked(true)
        let later = f.write(40, 90, to: 100, 90)
        f.editor.selection = []
        tap(70, 90)
        #expect(f.editor.selection == [f.note])
        tap(70, 90)
        #expect(f.editor.selection == [later])
        f.editor.selection = [f.note]
        f.editor.setLocked(false)
        let other = f.editor.insert(.shape(Shape(kind: .star, frame: tableBox(400, 0, 50, 50))), select: false)
        f.editor.selection = [f.note, other]
        f.editor.group()
        f.editor.selection = []
        tap(70, 50)
        #expect(f.editor.selection == [f.note, other])
        tap(70, 50)
        #expect(f.editor.selection == [word])
        f.editor.selection = [f.note, other]
        f.editor.ungroup()
        tap(70, 50)
        #expect(f.editor.selection == [f.note, other], "a choice of several is not given up for a tap")
    }

    @Test func aCoverIsOpenedByWhatIsWrittenOnIt() {
        f.editor.selection = [f.note]
        f.editor.setCover(true)
        f.editor.selection = []
        tap(70, 50)
        #expect(controller.openCovers == [f.note])
        #expect(controller.openedCovers.map(\.id) == [f.note, word], "and the writing is out of the way")
        #expect(controller.openedCovers.last?.strokes.isEmpty == true)
        controller.doubleClick(at: Point(x: 70, y: 50))
        #expect(f.editor.selection == [f.note])
        controller.isReading = true
        tap(70, 50)
        #expect(controller.openCovers.isEmpty)
    }
}
