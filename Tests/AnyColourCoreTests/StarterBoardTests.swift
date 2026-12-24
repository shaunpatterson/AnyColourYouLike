import Foundation
import Testing

@testable import AnyColourCore

struct StarterBoardTests {
    private let c = CanvasController(editor: Editor(board: StarterBoard.fill(Board(title: ""))))

    private var ticked: [Bool] {
        guard let text = c.editor.item(StarterBoard.list)?.content.richText else { return [] }
        return (0..<text.lineCount).map { text.line($0).checked == true }
    }

    private func attempt(_ act: () -> Void) -> [Bool] {
        act()
        c.tickStarter(from: 1)
        return ticked
    }

    @Test func eachThingTriedTicksItsOwnLine() {
        #expect(c.isStarting && attempt {} == [false, false, false, false, false])
        #expect(
            attempt { c.editor.insert(.ink([drawn([at(0, 400), at(90, 400)])])) } == [true, false, false, false, false])
        // An empty note is only half of it.
        let note = c.editor.insert(.sticky(Sticky(frame: tableBox(0, 500, 90, 90))))
        #expect(attempt {} == [true, false, false, false, false])
        #expect(attempt { c.editor.setText("Hi", of: note) } == [true, true, false, false, false])
        c.editor.selection = [StarterBoard.note]
        #expect(attempt { c.editor.move(by: Point(x: 250, y: 0)) } == [true, true, true, false, false])
        #expect(attempt { c.editor.undo() } == [true, true, true, true, false], "moving it back unticks nothing")
        #expect(attempt { c.viewport.zoom = 0.7 } == [true, true, true, true, true])
        #expect(!c.isStarting, "there is nothing left to watch for")
    }

    @Test func undoTakesBackWhatThePersonDidAndNotTheTick() {
        let drawing = c.editor.insert(.ink([drawn([at(0, 400), at(90, 400)])]))
        c.tickStarter(from: 1)
        c.editor.undo()
        #expect(c.editor.item(drawing) == nil && ticked[0])
        c.tickStarter(from: 1)
        c.editor.redo()
        #expect(c.editor.item(drawing) != nil, "ticking did not lose what could be redone")
    }

    @Test func anOrdinaryBoardIsLeftAlone() {
        let plain = CanvasController(editor: Editor(board: Board(title: "")))
        plain.editor.insert(.ink([drawn([at(0, 0), at(90, 0)])]))
        let before = plain.editor.board
        plain.tickStarter(from: 1)
        #expect(!plain.isStarting && plain.editor.board == before)
    }

    @Test func aStarterBoardOpensAgainAsItWasLeft() async throws {
        let url = FileManager.default.temporaryDirectory.appending(path: "\(UUID()).anycolour")
        defer { try? FileManager.default.removeItem(at: url) }
        c.editor.insert(.ink([drawn([at(0, 400), at(90, 400)])]))
        c.tickStarter(from: 1)
        try await BoardStore(url: url).save(c.editor.board)
        let again = CanvasController(editor: Editor(board: try await BoardStore(url: url).load()))
        #expect(again.isStarting && StarterBoard.left(on: again.editor.board).count == 4)
    }
}
