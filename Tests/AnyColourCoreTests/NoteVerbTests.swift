import Foundation
import Testing

@testable import AnyColourCore

/// Whatever is done to a note is done to what is written on it, in one step.
@Suite struct NoteVerbTests {
    private typealias Verb = @Sendable (Editor) -> Void

    /// Does something to the note, and checks that the writing ends up where `place` says, and that one undo and one
    /// redo are enough.
    private func check(_ start: Point, _ end: Point, _ verb: Verb, sourceLocation: SourceLocation = #_sourceLocation) {
        let f = NoteFixture()
        let word = f.write(40, 50, to: 100, 50)
        f.editor.insert(.sticky(Sticky(frame: tableBox(600, 300, 100, 100))), select: false)
        let before = f.editor.board
        f.editor.selection = [f.note]
        verb(f.editor)
        #expect(isNear(f.start(word), start), "\(f.start(word))", sourceLocation: sourceLocation)
        #expect(isNear(f.end(word), end), "\(f.end(word))", sourceLocation: sourceLocation)
        #expect(f.home(word) == f.note, sourceLocation: sourceLocation)
        let after = f.editor.board
        f.editor.undo()
        #expect(f.editor.board == before, sourceLocation: sourceLocation)
        f.editor.redo()
        #expect(f.editor.board == after, sourceLocation: sourceLocation)
    }

    @Test func movingTakesItAlong() {
        check(Point(x: 47, y: 38), Point(x: 107, y: 38)) { $0.move(by: Point(x: 7, y: -12)) }
        check(Point(x: 440, y: 150), Point(x: 500, y: 150)) { $0.setFrame(tableBox(400, 100, 200, 200)) }
        check(Point(x: 640, y: 50), Point(x: 700, y: 50)) { editor in
            editor.selection = Set(editor.board.items.filter(\.isNote).map(\.id))
            editor.beginTransaction()
            // The right edges level: the larger note goes to 500.
            editor.align(.right)
            editor.move(by: Point(x: 100, y: 0))
            editor.endTransaction()
        }
    }

    @Test func aResizedNoteLeavesItsSizeAndItsDistanceFromTheTopLeftCorner() {
        check(Point(x: 40, y: 50), Point(x: 100, y: 50)) { $0.resize(to: tableBox(0, 0, 500, 300)) }
        // By the handle at the top left.
        check(Point(x: -60, y: 0), Point(x: 0, y: 0)) { $0.resize(to: tableBox(-100, -50, 300, 250)) }
        // Smaller than the writing, and back.
        check(Point(x: 40, y: 50), Point(x: 100, y: 50)) { editor in
            editor.beginTransaction()
            editor.resize(to: tableBox(0, 0, 20, 20))
            editor.resize(to: tableBox(0, 0, 200, 200))
            editor.resize(to: tableBox(0, 0, 30, 30))
            editor.endTransaction()
        }
    }

    @Test func aTurnedNoteTurnsIt() {
        // A quarter to the right about the middle of the note, at 100, 100.
        check(Point(x: 150, y: 40), Point(x: 150, y: 100)) { $0.rotate(by: .pi / 2) }
        check(Point(x: 40, y: 50), Point(x: 100, y: 50)) { editor in
            editor.beginTransaction()
            for _ in 0..<7 { editor.rotate(by: 0.3) }
            editor.resetRotation()
            editor.endTransaction()
        }
        // Like the words of the note, it is turned the other way by a flip, and still to be read.
        check(Point(x: 160, y: 160), Point(x: 160, y: 100)) { editor in
            editor.beginTransaction()
            editor.rotate(by: .pi / 2)
            editor.flip(.horizontal)
            editor.move(by: Point(x: 110, y: 0))
            editor.endTransaction()
        }
    }

    @Test func aTurnedNoteThatGrowsKeepsItsWritingInPlace() {
        let f = NoteFixture()
        f.editor.selection = [f.note]
        f.editor.rotate(by: .pi / 2)
        // As it is seen, the top left corner of the note is at 200, 0.
        let word = f.write(150, 40, to: 150, 100)
        let controller = CanvasController(editor: f.editor)
        controller.pointerDown(at: controller.position(of: .bottomRight) ?? .zero, time: 0)
        controller.pointerMoved(to: Point(x: -100, y: 400), time: 1)
        controller.pointerUp(at: Point(x: -100, y: 400), time: 2)
        #expect(f.editor.item(f.note)?.frame.width == 400)
        #expect(isNear(f.start(word), Point(x: 150, y: 40)) && isNear(f.end(word), Point(x: 150, y: 100)))
    }

    @Test func deletingCopyingAndScratchingOut() {
        let f = NoteFixture()
        let word = f.write(40, 50, to: 100, 50)
        let beside = f.write(210, 50, to: 290, 50)
        f.editor.selection = [f.note]
        f.editor.copy()
        f.editor.delete()
        #expect(f.order == [beside])
        f.editor.paste()
        #expect(f.editor.board.items.count == 3 && f.editor.selection.count == 1)
        let copy = f.editor.board.items[2]
        #expect(copy.meta.container == f.editor.board.items[1].id && copy.id != word)
        #expect(copy.strokes[0].boardPoints[0] == Point(x: 64, y: 74))
        f.editor.cut()
        #expect(f.order == [beside])
        f.editor.undo()
        // A copy of the writing alone goes on the note under it, and elsewhere is a drawing like any other.
        f.editor.selection = [copy.id]
        f.editor.duplicate()
        #expect(f.editor.selectedItems.map(\.meta.container) == [copy.meta.container])
        let other = Editor(board: Board(title: ""))
        other.clipboard = f.editor.clipboard
        other.paste()
        #expect(other.board.items.count == 2 && other.board.items[1].meta.container == other.board.items[0].id)
        other.selection = [other.board.items[0].id]
        other.move(by: Point(x: 5, y: 5))
        #expect(other.board.items[1].strokes[0].boardPoints[0] == copy.strokes[0].boardPoints[0] + Point(x: 29, y: 29))
        let third = Editor(board: Board(title: ""))
        third.clipboard = [copy]
        third.paste()
        #expect(third.board.items.map(\.meta.container) == [nil])
        // Scribbled over, a note goes with everything on it.
        let g = NoteFixture()
        g.write(10, 190, to: 30, 190)
        let scrub = pen((0..<14).map { Point(x: $0.isMultiple(of: 2) ? 5 : 195, y: 5 + Double($0) * 13) })
        #expect(g.editor.scratchOut(scrub, minimumSize: 10) && g.editor.board.items.isEmpty)
    }

    @Test func orderAndLinesGoWithTheNote() {
        let f = NoteFixture()
        let word = f.write(40, 50, to: 100, 50)
        let other = f.editor.insert(.sticky(Sticky(frame: tableBox(400, 0, 50, 50))), select: false)
        f.editor.selection = [f.note]
        f.editor.bringToFront()
        #expect(f.order == [other, f.note, word])
        f.editor.sendBackward()
        #expect(f.order == [f.note, word, other])
        f.editor.bringForward()
        f.editor.sendToBack()
        #expect(f.order == [f.note, word, other])
        // A line drawn from the writing is a line from the note.
        let controller = CanvasController(editor: f.editor)
        controller.tool = .connector(arrow: true)
        controller.pointerDown(at: Point(x: 70, y: 50), time: 0)
        controller.pointerUp(at: Point(x: 425, y: 25), time: 1)
        guard case .connector(let line)? = f.editor.selectedItems.first?.content else {
            Issue.record("no line")
            return
        }
        #expect(line.start.item == f.note && line.end.item == other)
        f.editor.tidyMindMap(from: other)
        f.move(other, by: 0, 300)
        f.editor.tidyMindMap(from: f.note)
        #expect(f.start(word) == Point(x: 40, y: 50))
        // Back from the other end, so that it is the written note that is moved.
        f.editor.insert(
            .connector(Connector(start: .init(item: other, point: .zero), end: .init(item: f.note, point: .zero))),
            select: false)
        let corner = f.editor.item(f.note)?.frame ?? tableBox(0, 0, 0, 0)
        f.editor.tidyMindMap(from: other)
        let moved = f.editor.item(f.note)?.frame ?? corner
        #expect(moved != corner && isNear(f.start(word), Point(x: moved.x + 40, y: moved.y + 50)))
    }

    @Test func tidyingKeepsNotesAndTheirWritingTogether() {
        let f = NoteFixture()
        var words = [f.write(40, 50, to: 100, 50)]
        for i in 1...3 {
            let x = Double(i) * 260
            f.editor.insert(.sticky(Sticky(frame: tableBox(x, Double(i) * 20, 200, 200))), select: false)
            words.append(f.write(x + 40, Double(i) * 20 + 50, to: x + 100, Double(i) * 20 + 50))
        }
        func check() {
            for word in words {
                let note = f.home(word).flatMap(f.editor.item)?.frame ?? tableBox(-1, -1, 0, 0)
                #expect(isNear(f.start(word), Point(x: note.x + 40, y: note.y + 50)))
            }
        }
        f.editor.selectAll()
        #expect(f.editor.selection.count == 4, "notes stand for what is on them")
        f.editor.tidyUp()
        #expect(Set(f.editor.board.items.filter(\.isNote).map(\.frame.y)) == [0])
        check()
        f.editor.selection = Set(f.order)
        f.editor.stackByColor()
        #expect(Set(f.editor.board.items.filter(\.isNote).map(\.frame.x)) == [0])
        check()
        f.editor.selectAll()
        f.editor.frameSelection()
        let frame = f.editor.selection
        f.editor.tidyUp()
        check()
        f.editor.selection = frame
        f.editor.move(by: Point(x: 50, y: 50))
        check()
        #expect(Set(words.compactMap(f.home)).count == 4)
    }

    @Test func aNoteInATableTakesItsWritingIntoTheCell() {
        let f = NoteFixture()
        let word = f.write(40, 50, to: 100, 50)
        let table = f.editor.insert(.table(Table(frame: tableBox(500, 500, 300, 200), rows: 1, columns: 1)))
        f.editor.selection = [f.note]
        f.editor.put(in: CellAnchor(table: table, row: 0, column: 0))
        let corner = f.editor.item(f.note)?.frame ?? tableBox(0, 0, 0, 0)
        #expect(corner.x > 500 && isNear(f.start(word), Point(x: corner.x + 40, y: corner.y + 50)))
        f.move(table, by: 11, 13)
        #expect(isNear(f.start(word), Point(x: corner.x + 51, y: corner.y + 63)))
        f.editor.selection = [word]
        f.editor.put(in: CellAnchor(table: table, row: 0, column: 0))
        #expect(f.home(word) == nil && f.editor.item(word)?.strokes.first?.onNote == nil)
    }
}
