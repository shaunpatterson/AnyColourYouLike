import Foundation
import Testing

@testable import AnyColourCore

struct ReadingTests {
    private let c = CanvasController(editor: Editor(board: Board(title: "")))

    private func drag(_ from: Point, _ to: Point) {
        c.pointerDown(at: from, time: 0)
        c.pointerMoved(to: to, time: 0.1)
        c.pointerUp(at: to, time: 0.2)
    }

    @Test func nothingDoneWhileReadingChangesTheBoard() {
        let note = c.editor.insert(.sticky(Sticky(frame: tableBox(0, 0, 100, 100), text: "Hi")))
        c.editingItem = note
        c.typing?.edited("Hello", caret: 5)
        c.isReading = true
        let before = c.editor.board
        #expect(before.items.first?.text == "Hello", "what was being typed is kept")
        c.tool = .pen
        drag(Point(x: 50, y: 50), Point(x: 90, y: 90))
        c.editor.selectAll()
        c.editor.delete()
        c.editor.insert(.text(TextBox(frame: tableBox(0, 0, 9, 9), text: "x")))
        c.editor.rename("Other")
        c.editor.undo()
        #expect(c.editor.board == before && !c.editor.canUndo)
        #expect(c.viewport.origin == Point(x: -40, y: -40), "a finger scrolls whatever tool was chosen")
        c.isReading = false
        c.editor.undo()
        #expect(c.editor.board != before, "editing goes on where it stopped")
    }

    @Test func othersCanStillChangeTheBoardMeanwhile() {
        c.isReading = true
        var theirs = c.editor.board
        theirs.items.append(Item(content: .sticky(Sticky(frame: tableBox(0, 0, 9, 9), text: "Theirs"))))
        c.editor.integrate(theirs)
        #expect(c.editor.board.items.map(\.text) == ["Theirs"])
    }

    @Test func thePencilScrollsLikeAFinger() {
        let settings = TouchSettings(pencilDraws: true, fingerDraws: true, oneFingerScrolls: true, tapsUndo: true)
        c.tool = .hand
        #expect(c.routing(settings).role(pencil: true, onHandle: false) == .ink)
        c.isReading = true
        #expect(c.routing(settings).role(pencil: true, onHandle: false) == .tool)
    }

    @Test func aTapOpensACardAndADragOverItDoesNot() {
        let card = c.editor.insert(
            .link(LinkCard(frame: tableBox(0, 0, 200, 80), url: "https://example.com", title: "")))
        drag(Point(x: 20, y: 20), Point(x: 20, y: 20))
        c.isReading = true
        #expect(c.activatedItem == nil)
        drag(Point(x: 20, y: 20), Point(x: 60, y: 20))
        #expect(c.activatedItem == nil)
        drag(Point(x: 100, y: 20), Point(x: 100, y: 20))
        #expect(c.activatedItem == card)
    }
}
