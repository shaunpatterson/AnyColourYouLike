import Foundation
import Testing

@testable import AnyColourCore

struct TypingTests {
    @Test func typingAcrossCellsIsOneUndoStep() {
        let f = TableFixture()
        let c = CanvasController(editor: f.editor)
        let before = f.editor.board
        c.type("lost", cell: 0)
        #expect(f.editor.board == before, "nothing is open for typing")
        c.editingItem = f.table
        for text in ["W", "Wh", "Who"] { c.type(text, cell: 0) }
        c.type("When", cell: 1)
        #expect(f.grid.cells.prefix(2) == ["Who", "When"])
        c.editingItem = nil
        f.editor.undo()
        #expect(f.editor.board == before)
        f.editor.redo()
        #expect(f.grid.cells.prefix(2) == ["Who", "When"])
    }

    @Test func indentingWorksOnTheSelectionWhenNothingIsBeingTyped() throws {
        let editor = Editor(board: Board(title: ""))
        let id = editor.insert(
            .text(TextBox(frame: tableBox(0, 0, 200, 80), text: "one\ntwo")))
        let c = CanvasController(editor: editor)
        c.setList(.bullet)
        c.indentText(by: 1)
        let levels = {
            let text = try #require(editor.item(id)?.content.richText)
            return (0..<text.lineCount).map { text.line($0).level }
        }
        #expect(try levels() == [1, 1])
        c.indentText(by: -1)
        #expect(try levels() == [0, 0])
    }
}
