import Foundation
import Testing

@testable import AnyColourCore

private let christmas = DueDate("2026-12-24")
private let newYear = DueDate("2027-01-01T00:00")

private struct Edit {
    let new: String
    let caret: Int
    let dues: [DueDate?]

    init(_ new: String, _ caret: Int, _ dues: [DueDate?]) { (self.new, self.caret, self.dues) = (new, caret, dues) }
}

private extension RichText {
    var dues: [DueDate?] { (0..<lineCount).map { line($0).due } }
}

/// Three lines, the middle one due.
private func list() -> RichText {
    var rich = RichText("milk\neggs\ntea")
    rich.setList(.checklist, lines: 0...2)
    rich.setDue(christmas, line: 1)
    return rich
}

@Suite
struct DueLineTests {
    @Test func aDateStaysWithItsLineThroughTyping() {
        let edits = [
            Edit("milk\nsix eggs\ntea", 9, [nil, christmas, nil]),
            Edit("milk\nbread\neggs\ntea", 11, [nil, nil, christmas, nil]),
            // Split: the first part keeps it, and a new line has none.
            Edit("milk\neg\ngs\ntea", 8, [nil, christmas, nil, nil]),
            Edit("milk\n\neggs\ntea", 6, [nil, nil, christmas, nil]),
            // Joined with the line above or below.
            Edit("milkeggs\ntea", 4, [christmas, nil]), Edit("milk\neggstea", 9, [nil, christmas]),
            // Taken out whole.
            Edit("milk\ntea", 5, [nil, nil]), Edit("milk\ntea", 4, [nil, nil]), Edit("tea", 0, [nil]),
            Edit("", 0, [nil]),
        ]
        for edit in edits {
            var typed = list()
            typed.setText(edit.new, caret: edit.caret)
            #expect(typed.dues == edit.dues, "\(edit.new.debugDescription)")
        }
    }

    @Test func ofTwoLinesMadeOneTheFirstDateCounts() {
        var rich = list()
        rich.setDue(newYear, line: 0)
        rich.setText("milkeggs\ntea", caret: 4)
        #expect(rich.dues == [newYear, nil])
    }

    @Test func onlyChecklistLinesHaveDates() {
        var rich = list()
        rich.toggleCheck(line: 1)
        #expect(rich.dues[1] == christmas, "a ticked line keeps it")
        rich.setList(.checklist, lines: 0...2)
        #expect(rich.dues[1] == christmas)
        rich.setList(.bullet, lines: 1...1)
        rich.setDue(newYear, line: 1)
        #expect(rich.dues == [nil, nil, nil])
        rich.setDue(newYear, line: 7)
        rich.setDue(newYear, line: -1)
        #expect(rich.dues == [nil, nil, nil])
    }

    /// What the app knew of a line before there were dates.
    private struct OldLine: Codable, Equatable {
        var list: TextLine.List?
        var indent: Int?
        var checked: Bool?
    }

    private struct OldFormatting: Decodable {
        var lines: [OldLine]
    }

    @Test func olderCopiesOfTheAppStillReadTheList() throws {
        var rich = list()
        rich.toggleCheck(line: 1)
        let data = try JSONEncoder().encode(rich.formatting)
        let old = try JSONDecoder().decode(OldFormatting.self, from: data)
        #expect(old.lines.map(\.list) == [.checklist, .checklist, .checklist] && old.lines[1].checked == true)
    }

    @Test(arguments: [#""2026-02-31""#, "7", "null", #"{"day":3}"#, #""""#])
    func aDateThatMakesNoSenseLeavesTheBox(due: String) throws {
        let json = #"{"lines":[{"list":"checklist","checked":true,"due":\#(due)}]}"#
        let rich = RichText("milk", formatting: try JSONDecoder().decode(TextFormatting.self, from: Data(json.utf8)))
        #expect(rich.checks == [true] && rich.dues == [nil])
    }

    // MARK: On the board

    private func note() -> Item {
        var content = Item.Content.sticky(Sticky(frame: Rect(x: 0, y: 0, width: 200, height: 200)))
        content.richText = list()
        return Item(content: content)
    }

    private func dues(_ controller: CanvasController, _ id: UUID) -> [DueDate?] {
        controller.editor.item(id)?.content.richText?.dues ?? []
    }

    @Test func theLinesInHandAreThoseTheCursorIsInOrAllOfTheItem() {
        let item = note()
        let controller = CanvasController(editor: Editor(board: Board(title: "t", items: [item])))
        #expect(controller.boxesInHand.isEmpty)
        controller.editor.selectAll()
        #expect(controller.boxesInHand.map(\.line) == [0, 1, 2])
        controller.setDue(newYear, of: controller.boxesInHand)
        #expect(dues(controller, item.id) == [newYear, newYear, newYear])
        controller.editor.undo()
        #expect(dues(controller, item.id) == [nil, christmas, nil])

        controller.editingItem = item.id
        controller.typing?.select(0..<0, in: "milk\neggs\ntea")
        controller.typing?.edited("oat milk\neggs\ntea", caret: 4)
        controller.setDue(newYear, of: controller.boxesInHand)
        #expect(dues(controller, item.id) == [newYear, christmas, nil])
        controller.editingItem = nil
        controller.editor.undo()
        #expect(controller.editor.item(item.id)?.content == item.content, "one step with the typing around it")

        controller.editor.selectAll()
        controller.editor.setLocked(true)
        #expect(controller.boxesInHand.isEmpty)
        controller.setDue(nil, of: [CheckBox(item: item.id, line: 1)])
        #expect(dues(controller, item.id)[1] == christmas)
    }

    @Test func wordsFromAMenuGoWhereTheCursorIsOrOnTheBoard() throws {
        let controller = CanvasController(editor: Editor(board: Board(title: "t", items: [note()])))
        let editor = controller.editor
        controller.editingItem = editor.board.items[0].id
        controller.typing?.select(0..<4, in: "milk\neggs\ntea")
        controller.insertWords("24 Dec 👋", around: .zero)
        controller.insertWords("!", around: .zero)
        #expect(editor.board.items[0].text == "24 Dec 👋!\neggs\ntea" && editor.board.items.count == 1)
        controller.editingItem = nil
        controller.insertWords("December 24, 2026", around: Point(x: 500, y: 400))
        let made = try #require(editor.selectedItems.first)
        #expect(made.text == "December 24, 2026" && made.frame.center == Point(x: 500, y: 400))
        editor.undo()
        #expect(editor.board.items.count == 1)
    }

    @Test func undoingAnOldTickLeavesADateSomebodyElseSetOnAnotherNote() throws {
        let start = Board(title: "t", items: [note(), note()])
        var mine = Replica(sharing: start)
        var theirs = try Replica(joining: mine)
        let (first, second) = (start.items[0].id, start.items[1].id)
        try theirs.receive(mine.edit { $0.toggleCheck(line: 0, of: first) })
        try mine.receive(theirs.edit { $0.setDue(newYear, of: [CheckBox(item: second, line: 2)]) })
        try theirs.receive(mine.edit { $0.undo() })
        #expect(mine.shared == theirs.shared)
        #expect(mine.shared.items[0].content == start.items[0].content)
        #expect(mine.shared.items[1].content.richText?.dues == [nil, christmas, newYear])
    }
}
