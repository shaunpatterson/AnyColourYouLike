import Foundation
import Testing

@testable import AnyColourCore

/// Which strokes belong to a note.
@Suite struct NoteWritingRuleTests {
    @Test func aStrokeBelongsToTheNoteItStartsOnWithFourFifthsOfItsLength() {
        let f = NoteFixture()
        #expect(f.home(f.write(20, 100, to: 180, 100)) == f.note)
        #expect(f.home(f.write(120, 50, to: 220, 50)) == f.note, "exactly four fifths")
        #expect(f.home(f.write(120, 60, to: 221, 60)) == nil, "just less")
        #expect(f.home(f.write(220, 70, to: 20, 70)) == nil, "it ends on the note, but does not start there")
        #expect(f.home(f.write(50, 80, to: 50, 80)) == f.note, "a dot")
        #expect(f.home(f.write(250, 80, to: 250, 80)) == nil)
    }

    @Test func aCircleRoundANoteAndALineAcrossTwoBelongToNeither() {
        let f = NoteFixture()
        let next = f.editor.insert(.sticky(Sticky(frame: tableBox(220, 0, 200, 200))), select: false)
        #expect(f.home(f.write(100, 100, to: 320, 100)) == nil)
        f.editor.addStroke(
            pen([(-10, -10), (210, -10), (210, 210), (-10, 210), (-10, -10)].map { Point(x: $0.0, y: $0.1) }))
        #expect(f.editor.board.items.last?.meta.container == nil)
        #expect(f.home(f.write(230, 20, to: 300, 20)) == next)
    }

    @Test func theNoteInFrontTakesItUnlessSomethingLiesOverIt() {
        let f = NoteFixture()
        let front = f.editor.insert(.sticky(Sticky(frame: tableBox(100, 100, 200, 200))), select: false)
        #expect(f.home(f.write(110, 110, to: 190, 190)) == front)
        #expect(f.home(f.write(10, 10, to: 90, 90)) == f.note)
        // Across a picture on the note, nobody is writing on the note. A line or a ring round it does not matter.
        f.editor.insert(.shape(Shape(kind: .ellipse, frame: tableBox(-20, -20, 200, 100), fill: nil)), select: false)
        #expect(f.home(f.write(10, 20, to: 90, 20)) == f.note)
        f.editor.insert(.shape(Shape(kind: .rectangle, frame: tableBox(0, 0, 80, 80), fill: .red)), select: false)
        #expect(f.home(f.write(10, 30, to: 70, 30)) == nil)
    }

    @Test func aTurnedNoteIsWhereItIsSeen() {
        let f = NoteFixture()
        f.editor.selection = [f.note]
        f.editor.rotate(by: .pi / 4)
        // The corner that was at the top left points up now.
        #expect(f.home(f.write(100, -30, to: 100, 100)) == f.note)
        #expect(f.home(f.write(5, 5, to: 30, 5)) == nil, "on the board, where the corner was")
    }

    @Test func whatIsOnANoteIsNotJoinedToWhatIsBesideIt() {
        let f = NoteFixture()
        let on = f.write(20, 20, to: 60, 20)
        let beside = f.write(210, 20, to: 260, 20)
        #expect(on != beside && f.home(beside) == nil)
        // Back on the note, what is there is added to.
        #expect(f.write(20, 40, to: 60, 40) == on && f.editor.item(on)?.strokes.count == 2)
        for i in 0..<40 { f.write(20, 50 + Double(i), to: 60, 50 + Double(i)) }
        let written = f.editor.board.items.filter { $0.meta.container == f.note }
        #expect(written.map(\.strokes.count) == [32, 10], "in groups, which keeps large boards fast")
    }

    @Test func aLockedNoteStillTakesWritingThatCanBeRubbedOut() {
        let f = NoteFixture()
        let first = f.write(20, 20, to: 60, 20)
        f.editor.selection = [f.note]
        f.editor.setLocked(true)
        #expect(f.editor.item(first)?.locked == true)
        let second = f.write(20, 60, to: 60, 60)
        #expect(second != first && f.home(second) == f.note)
        f.editor.erase(at: Point(x: 40, y: 60), radius: 3)
        f.editor.erase(at: Point(x: 40, y: 20), radius: 3)
        #expect(f.editor.item(second) == nil && f.editor.item(first) != nil)
        f.editor.setLocked(false)
        #expect(f.editor.item(first)?.locked == false)
    }

    @Test func writingGoesOnTheLayerOfItsNoteUnlessThatIsLocked() {
        let f = NoteFixture()
        let top = f.editor.addLayer(named: "Top")
        let writing = f.write(20, 20, to: 60, 20)
        #expect(f.editor.item(writing)?.meta.layer == nil)
        f.editor.selection = [f.note]
        let notes = f.editor.addLayer(named: "Notes")
        f.editor.moveSelection(toLayer: notes)
        #expect(f.editor.item(writing)?.meta.layer == notes)
        f.editor.setLayer(notes, hidden: true)
        #expect(f.editor.board.visibleItems.isEmpty, "hidden with the note")
        f.editor.setLayer(notes, hidden: false)
        f.editor.setLayer(notes, locked: true)
        f.editor.activeLayer = top
        let later = f.write(20, 60, to: 60, 60)
        #expect(f.home(later) == f.note && f.editor.item(later)?.meta.layer == top)
    }

    @Test func oldBoardsStayAsTheyAreUntilSomebodyAsks() {
        let note = Item(content: .sticky(Sticky(frame: tableBox(0, 0, 200, 200))))
        let ink = Item(content: .ink([inkLine(20, 20, to: 60, 20), inkLine(20, 40, to: 260, 40)]))
        let editor = Editor(board: Board(title: "", items: [note, ink]))
        editor.selection = [note.id]
        editor.move(by: Point(x: 10, y: 0))
        #expect(editor.item(ink.id) == ink)
        // Rubbing out what was beside the note is not putting the rest on it.
        editor.erase(at: Point(x: 250, y: 40), radius: 3)
        #expect(editor.item(ink.id)?.meta.container == nil)
    }
}
