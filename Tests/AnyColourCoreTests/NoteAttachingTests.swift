import Foundation
import Testing

@testable import AnyColourCore

/// Attaching and detaching by command, and by dragging.
@Suite struct NoteAttachingTests {
    @Test func attachAndDetachAreOneStepEach() {
        let note = Item(content: .sticky(Sticky(frame: tableBox(0, 0, 200, 200))), group: UUID())
        let ink = Item(content: .ink([inkLine(20, 20, to: 60, 20)]), group: note.group)
        let editor = Editor(board: Board(title: "", items: [note, ink]))
        editor.select(note.id)
        #expect(editor.canAttachToNote && !editor.canDetachFromNote)
        let before = editor.board
        editor.attachToNote()
        #expect(editor.item(ink.id)?.meta.container == note.id && editor.selection == [note.id])
        #expect(editor.board.items.allSatisfy { $0.group == nil }, "the group has nothing left to do")
        #expect(!editor.canAttachToNote && editor.canDetachFromNote)
        editor.move(by: Point(x: 100, y: 0))
        let detached = editor.board
        editor.detachFromNote()
        #expect(editor.item(ink.id)?.meta.container == nil && editor.selection == [ink.id])
        #expect(editor.item(ink.id)?.frame == detached.items[1].frame)
        #expect(editor.item(ink.id)?.strokes.first?.onNote == nil)
        editor.selection = [note.id]
        editor.move(by: Point(x: 100, y: 0))
        #expect(editor.item(ink.id)?.frame == detached.items[1].frame)
        for _ in 0..<4 { editor.undo() }
        #expect(editor.board == before && !editor.canUndo)
    }

    @Test func attachingNeedsOneNoteAndSomethingDrawn() {
        let f = NoteFixture()
        let ink = f.write(300, 20, to: 360, 20)
        f.editor.selection = [ink]
        #expect(!f.editor.canAttachToNote && !f.editor.canDetachFromNote)
        let other = f.editor.insert(.sticky(Sticky(frame: tableBox(500, 0, 50, 50))))
        f.editor.selection = [ink, f.note, other]
        #expect(!f.editor.canAttachToNote, "on which of the two?")
        f.editor.selection = [ink, f.note]
        f.editor.attachToNote()
        #expect(f.home(ink) == f.note, "wherever it is")
        f.move(f.note, by: 0, 50)
        #expect(f.start(ink) == Point(x: 300, y: 70))
        f.editor.selection = [f.note]
        f.editor.duplicate()
        #expect(f.editor.board.items.count { $0.isInk && $0.meta.container != nil } == 2, "the copy is attached too")
        f.editor.isReadOnly = true
        f.editor.selection = [f.note]
        f.editor.detachFromNote()
        #expect(f.home(ink) == f.note)
    }

    @Test func writingDraggedOffIsFreeAndDroppedOnAnotherNoteIsOnThat() {
        let f = NoteFixture()
        let next = f.editor.insert(.sticky(Sticky(frame: tableBox(300, 0, 200, 200))), select: false)
        let word = f.write(20, 20, to: 100, 20)
        f.drag(word, by: 0, 30)
        #expect(f.home(word) == f.note, "within the note")
        f.drag(word, by: 130, 0)
        #expect(f.home(word) == f.note, "most of it is still there")
        f.drag(word, by: 40, 0)
        #expect(f.home(word) == nil)
        f.drag(word, by: 80, 0)
        #expect(f.home(word) == nil, "a part of it hangs over the edge")
        f.drag(word, by: 60, 0)
        #expect(f.home(word) == next)
        f.drag(next, by: 0, 500)
        #expect(isNear(f.start(word), Point(x: 330, y: 550)))
        f.editor.undo()
        f.editor.undo()
        #expect(f.home(word) == nil)
    }

    @Test func writingTakenOffANoteInAFrameIsInTheFrame() {
        let f = FrameFixture()
        let note = f.note(20, 20, side: 100, color: .yellow)
        f.editor.addStroke(inkLine(30, 60, to: 90, 60))
        let word = f.order.last ?? note
        #expect(f.home(word) == note && f.home(note) == f.frame)
        f.move(f.frame, by: 10, 5)
        #expect(f.editor.item(word)?.strokes.first?.boardPoints.first == Point(x: 40, y: 65))
        f.move(word, by: 150, 0)
        #expect(f.home(word) == f.frame)
        f.editor.selection = [word, note]
        f.editor.attachToNote()
        f.editor.selection = [f.frame]
        f.editor.duplicate()
        #expect(f.editor.board.items.count == 6)
        #expect(f.editor.board.items.last?.meta.container == f.editor.board.items[4].id)
        f.editor.undo()
        f.editor.selection = [note]
        f.editor.detachFromNote()
        #expect(f.home(word) == f.frame)
        f.editor.selection = [word, note]
        f.editor.attachToNote()
        f.editor.selection = [f.frame]
        f.editor.removeFrames()
        #expect(f.home(word) == note && f.home(note) == nil)
    }

    @Test func aGroupTakesWritingFromItsNoteUnlessTheNoteComesToo() {
        let f = NoteFixture()
        let word = f.write(20, 20, to: 100, 20)
        let shape = f.editor.insert(.shape(Shape(kind: .star, frame: tableBox(400, 0, 50, 50))))
        f.editor.selection = [f.note, word, shape]
        f.editor.group()
        #expect(f.home(word) == f.note && f.editor.item(word)?.group == nil)
        f.editor.select(shape)
        f.editor.move(by: Point(x: 10, y: 0))
        #expect(f.start(word) == Point(x: 30, y: 20))
        f.editor.ungroup()
        f.editor.selection = [word, shape]
        f.editor.group()
        #expect(f.home(word) == nil && f.editor.item(word)?.group != nil)
    }

    @Test func splittingAndJoiningWritingKeepsItOnItsNote() {
        let f = NoteFixture()
        let word = f.write(20, 20, to: 100, 20)
        f.write(20, 60, to: 100, 60)
        f.editor.selection = [word]
        f.editor.breakApart()
        #expect(f.editor.selection.count == 2 && f.editor.selection.allSatisfy { f.home($0) == f.note })
        f.editor.joinInk()
        #expect(f.editor.selectedItems.map(\.meta.container) == [f.note])
        f.editor.finishLasso([(0, 0), (150, 0), (150, 40), (0, 40)].map { Point(x: $0.0, y: $0.1) })
        #expect(f.editor.board.items.count == 3 && f.editor.selection.allSatisfy { f.home($0) == f.note })
        // Joined with what is elsewhere, it is no longer only on the note.
        let away = f.write(400, 20, to: 460, 20)
        f.editor.selection.insert(away)
        f.editor.joinInk()
        #expect(f.editor.selectedItems.map(\.meta.container) == [nil])
    }

    @Test func aLargeNoteLaidOverThisOneHidesTheWritingToo() {
        let f = NoteFixture()
        let front = f.editor.insert(.sticky(Sticky(frame: tableBox(400, 0, 300, 300))), select: false)
        let word = f.write(20, 20, to: 100, 20)
        #expect(f.order == [f.note, word, front])
        // Over what it crosses, whatever that is.
        let dot = f.editor.insert(
            .shape(Shape(kind: .ellipse, frame: tableBox(80, 100, 20, 20), fill: .red)), select: false)
        let arrow = f.write(20, 110, to: 100, 110)
        #expect(f.order == [f.note, word, front, dot, arrow] && f.home(arrow) == f.note)
        // The same for writing that is attached later.
        let loose = f.write(300, 20, to: 350, 20)
        f.editor.selection = [loose, f.note]
        f.editor.attachToNote()
        #expect(f.order == [f.note, loose, word, front, dot, arrow])
    }
}
