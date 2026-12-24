import Foundation
import Testing

@testable import AnyColourCore

@Suite struct OutlineSessionTests {
    private let editor = Editor(board: Board(title: "Plan"))
    private let controller: CanvasController
    private let frame: UUID
    private let notes: [UUID]

    init() {
        controller = CanvasController(editor: editor)
        frame = editor.addFrame(tableBox(0, 0, 400, 300))
        notes = ["Budget", "Approval", "Launch"].enumerated().map { [editor] in
            editor.note($1, 20 + 70 * Double($0), 20)
        }
        editor.arrow(notes[0], notes[1])
        editor.selection = []
    }

    private func names(_ session: OutlineSession) -> [String] { session.rows.map { session.outline.name(of: $0.id) } }

    @Test func rowsOpenAndCloseAndLinesArePutAwayAtFirst() {
        let session = OutlineSession(controller: controller)
        #expect(names(session) == ["Frame 1", "Budget", "Approval", "Launch"])
        session.setOpen(notes[0], true)
        #expect(names(session) == ["Frame 1", "Budget", "Arrow", "Approval", "Launch"])
        session.setOpen(frame, false)
        #expect(names(session) == ["Frame 1"])
        // What is picked on the canvas is brought to light.
        editor.selection = [notes[2]]
        session.followSelection()
        #expect(session.chosen == notes[2] && names(session).contains("Launch"))
        session.setOpen(notes[2], true)
        #expect(session.outline.row(notes[2]).map(session.isOpen) == false, "there is nothing to open")
    }

    @Test func searchingLooksInClosedRowsToo() {
        let session = OutlineSession(controller: controller)
        session.setOpen(frame, false)
        session.query = "AP"
        #expect(names(session) == ["Approval"])
        session.chooseFirst()
        #expect(editor.selection == [notes[1]])
        session.read([notes[2]: "nap"])
        #expect(names(session) == ["Approval", "Launch nap"], "also in what is written on it")
        session.query = ""
        #expect(names(session) == ["Frame 1"])
    }

    @Test func choosingSelectsAndTypingRenames() {
        let session = OutlineSession(controller: controller)
        controller.tool = .pen
        session.choose(notes[0])
        #expect(editor.selection == [notes[0]] && controller.tool == .select)
        session.beginRenaming(notes[1])
        #expect(session.renaming == notes[1] && editor.selection == [notes[1]])
        let before = editor.board
        session.rename(notes[1], to: "Sign-off")
        session.endRenaming()
        #expect(session.renaming == nil && session.outline.connections(of: notes[0]) == "leads to Sign-off")
        session.rename(notes[1], to: "Sign-off")
        editor.undo()
        #expect(editor.board == before, "one step")
        let table = editor.insert(.table(Table(frame: tableBox(0, 500, 90, 90), rows: 2, columns: 2)))
        session.refresh()
        session.beginRenaming(table)
        #expect(session.renaming == nil, "a table has many words")
    }

    @Test func aGroupIsChosenWholeAndOneOfItAlone() {
        editor.selection = [notes[0], notes[1]]
        editor.group()
        let session = OutlineSession(controller: controller)
        let group = session.outline.rows.first { $0.kind == .group }
        #expect(session.chosen == group?.id)
        session.choose(notes[0])
        #expect(editor.selection == [notes[0]])
        session.choose(group?.id)
        #expect(editor.selection == [notes[0], notes[1]])
        session.delete()
        #expect(names(session).contains("Launch") && !names(session).contains("Budget"))
        #expect(session.chosen != nil && editor.selection == session.chosen.map { [$0] })
    }

    @Test func deletingTakesTheNextRow() {
        let session = OutlineSession(controller: controller)
        session.choose(notes[1])
        session.delete()
        #expect(session.chosen == notes[2] && editor.selection == [notes[2]])
        session.delete()
        #expect(session.chosen == notes[0])
        session.choose(frame)
        session.delete()
        #expect(session.chosen == nil && editor.board.items.isEmpty)
        session.delete()
        editor.undo()
        session.refresh()
        #expect(names(session) == ["Frame 1", "Budget"])
    }

    @Test func addingIsReadyForAName() {
        let session = OutlineSession(controller: controller)
        session.query = "nothing"
        session.choose(frame)
        session.addNote(in: nil)
        #expect(session.query.isEmpty && session.renaming == session.chosen)
        #expect(session.renaming.flatMap(session.outline.row)?.parent == frame)
        session.addFrame(in: nil)
        #expect(session.renaming.flatMap(session.outline.row)?.kind == .frame)
    }

    /// The outline is a way round a board that is only looked at.
    @Test func readingGoesToRowsAndChangesNothing() {
        let session = OutlineSession(controller: controller)
        controller.isReading = true
        let before = editor.board
        session.choose(notes[0])
        #expect(session.chosen == notes[0] && editor.selection == [notes[0]])
        #expect(!session.canRename(notes[0]) && !controller.canConnect(notes[0]) && !editor.canTakeOut(notes[0]))
        #expect(!editor.canMove(notes[0], .later) && !editor.move(notes[0], .later))
        session.beginRenaming(notes[0])
        session.delete()
        for key: CanvasKey in [.enter, .delete, .arrow(.up, shift: true, option: false)] {
            #expect(!controller.press(key, in: nil))
        }
        #expect(session.renaming == nil && controller.editingItem == nil && editor.board == before)
    }

    @Test func aDragDoesNotDisturbTheListUntilItEnds() {
        let session = OutlineSession(controller: controller)
        let due = session.due
        controller.pointerDown(at: Point(x: 45, y: 45), time: 0)
        controller.pointerMoved(to: Point(x: 85, y: 85), time: 1)
        #expect(session.due == due && editor.revision != due)
        controller.pointerUp(at: Point(x: 85, y: 85), time: 2)
        #expect(session.due == editor.revision && session.due != due)
        controller.editingItem = notes[0]
        controller.type("longer", cell: 0)
        #expect(session.due != editor.revision)
    }
}
