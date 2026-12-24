import Foundation
import Testing

@testable import AnyColourCore

/// What is written on a note is what the note says, wherever that is told, unless a cover hides it.
@Suite struct NoteReadingTests {
    private let f = NoteFixture()
    private let word: UUID

    init() { word = f.write(40, 150, to: 100, 150) }

    /// The words of the outline as the app fills them in, once the handwriting has been read.
    private func read(_ outline: BoardOutline) -> BoardOutline {
        var outline = outline
        outline.words = Dictionary(uniqueKeysWithValues: outline.board.unread.map { ($0.id, "buy milk") })
        return outline
    }

    @Test func theOutlineSaysItWithTheNote() {
        let other = f.editor.insert(.sticky(Sticky(frame: tableBox(300, 0, 50, 50), text: "Shop")))
        f.editor.insert(
            .connector(
                Connector(start: .init(item: other, point: .zero), end: .init(item: f.note, point: .zero, arrow: true)))
        )
        var outline = read(f.editor.outline)
        #expect(outline.rows.map(\.id).contains(word) == false && outline.rows.count == 3)
        #expect(outline.name(of: f.note) == "buy milk" && outline.matches("MILK").map(\.id) == [f.note])
        #expect(outline.connections(of: other) == "leads to buy milk")
        f.editor.setText("Today", of: f.note)
        outline = read(f.editor.outline)
        #expect(outline.name(of: f.note) == "Today buy milk")
        #expect(outline.markdown().contains("- Today  \n  buy milk\n"))
        f.editor.selection = [f.note]
        f.editor.setList(.checklist)
        outline = read(f.editor.outline)
        #expect(outline.markdown().contains("  - [ ] Today\n  - buy milk\n"))
        // By itself it is an item like any other.
        f.editor.detachFromNote()
        #expect(read(f.editor.outline).rows.map(\.id).contains(word))
    }

    @Test func writingIsReadUprightAndAllOfANoteTogether() throws {
        let straight = f.editor.board.unread
        #expect(straight.map(\.id) == [f.note])
        f.editor.addStroke(inkLine(50, 20, to: 50, 60))
        f.editor.selection = [f.note]
        f.editor.rotate(by: 1)
        f.editor.move(by: Point(x: 500, y: 0))
        let turned = try #require(f.editor.board.unread.first)
        #expect(turned.strokes.count == 2)
        #expect(isNear(turned.strokes[0].boardPoints[1] - turned.strokes[0].boardPoints[0], Point(x: 60, y: 0)))
        // On a hidden layer nothing of the note is read.
        let layer = f.editor.addLayer(named: "Notes")
        f.editor.moveSelection(toLayer: layer)
        f.editor.setLayer(layer, hidden: true)
        #expect(f.editor.board.unread.isEmpty)
    }

    @Test func aCoverOverPartOfTheWritingHidesTheWordsOfTheNote() {
        f.editor.setText("Capital", of: f.note)
        let tail = f.write(150, 180, to: 230, 180)
        #expect(f.home(tail) == nil)
        f.editor.selection = [tail, f.note]
        f.editor.attachToNote()
        let controller = CanvasController(editor: f.editor)
        // Over the end of the writing that hangs over the edge of the note, and not over the note.
        let cover = f.editor.insert(.shape(Shape(kind: .rectangle, frame: tableBox(205, 170, 60, 20))))
        f.editor.setCover(true)
        let board = f.editor.board
        #expect(controller.hiding(board.items[0]) == .part && controller.outline.hidden.contains(f.note))
        #expect(controller.outline.matches("Capital").isEmpty && !controller.summary.contains("Capital"))
        #expect(board.withoutCovered.items.map(\.id) == [cover], "a note is left out whole")
        controller.toggleCover(cover)
        #expect(controller.outline.name(of: f.note) == "Capital")
        #expect(board.withoutCovers.items.count == 3)
        // A cover made for the note hides all that is written on it.
        f.editor.selection = [cover]
        f.editor.delete()
        f.editor.selection = [f.note]
        f.editor.coverSelection()
        #expect(f.editor.board.items.allSatisfy { $0.isCover || controller.hiding($0) == .all })
        #expect(f.editor.board.withoutCovered.items.count == 1)
    }

    @Test func whatIsWrittenOnACoverGoesWithTheCover() {
        f.editor.selection = [f.note]
        f.editor.setCover(true)
        let answer = f.editor.insert(.text(TextBox(frame: tableBox(20, 20, 50, 50), text: "Paris")))
        f.editor.sendToBack()
        let board = f.editor.board
        #expect(board.withoutCovers.items.map(\.id) == [answer])
        #expect(board.withoutCovered.items.map(\.id) == [f.note, word], "the answer is not in it")
        #expect(CanvasController(editor: f.editor).hiding(board.items[1]) == .nothing)
    }

    @Test func toDosAreTickedOnAWrittenNote() throws {
        f.editor.setText("Ring Ann", of: f.note)
        f.editor.selection = [f.note]
        f.editor.setList(.checklist)
        let toDo = try #require(f.editor.board.toDos.first)
        #expect(f.editor.board.toDos.count == 1 && toDo.words == "Ring Ann" && f.editor.setTicked(true, toDo))
        #expect(f.home(word) == f.note && f.start(word) == Point(x: 40, y: 150) && f.editor.board.toDos.isEmpty)
    }

    @Test func aFlowchartHasTheWordsOfWrittenNotes() throws {
        let done = f.editor.insert(.sticky(Sticky(frame: tableBox(300, 0, 100, 100), text: "Done")))
        f.editor.insert(
            .connector(
                Connector(start: .init(item: f.note, point: .zero), end: .init(item: done, point: .zero, arrow: true))))
        let chart = try #require(MermaidFlowchart(describing: f.editor.board.items, writing: [f.note: "buy milk"]))
        #expect(chart.nodes.map(\.text) == ["buy milk", "Done"] && chart.edges.count == 1)
        #expect(MermaidFlowchart(describing: f.editor.board.items)?.nodes.map(\.text) == ["", "Done"])
    }

    @Test func aShapeOfOnesOwnKeepsTheWritingOnItsNote() throws {
        f.editor.selection = [f.note]
        let kept = try ShapeContents(ShapeContents(f.editor.selectedWithContents, pictures: [:]).encoded())
        let other = Editor(board: Board(title: ""))
        other.insert(kept, around: Point(x: 1_000, y: 1_000))
        #expect(other.selection == [other.board.items[0].id])
        other.move(by: Point(x: 10, y: 0))
        #expect(isNear(other.board.items[1].strokes[0].boardPoints[0], Point(x: 950, y: 1_050)))
        // The writing alone is a drawing.
        let alone = try ShapeContents([f.editor.board.items[1]], pictures: [:])
        #expect(alone.items[0].meta.container == nil)
    }
}
