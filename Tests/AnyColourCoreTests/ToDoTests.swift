import Foundation
import Testing

@testable import AnyColourCore

/// A note with a checklist on it.
func checklist(_ words: String...) -> Item {
    var content = Item.Content.sticky(Sticky(frame: Rect(x: 0, y: 0, width: 200, height: 200)))
    var rich = RichText(words.joined(separator: "\n"))
    rich.setList(.checklist, lines: 0...(words.count - 1))
    content.richText = rich
    return Item(content: content)
}

private func words(_ list: ToDoList) -> [String] { list.toDos.map(\.words).sorted() }

/// A library with one board to a checklist.
private struct Shelf {
    let root = FileManager.default.temporaryDirectory.appending(path: "todo-\(UUID())")
    let library: Library
    let index: ToDoIndex

    init() throws {
        library = try Library(root: root)
        index = ToDoIndex(library: library)
    }

    func board(_ title: String, _ items: Item...) async throws -> UUID {
        var board = try await library.create(title: title)
        board.items = items
        try await library.save(board)
        return board.id
    }

    func remove() { try? FileManager.default.removeItem(at: root) }
}

@Suite
struct ToDoTests {
    @Test func everyEmptyBoxWithWordsBesideItIsToBeDone() {
        var (ticked, locked) = (checklist("milk", "", "  ", "tea"), checklist("rent"))
        ticked.content.richText?.toggleCheck(line: 0)
        ticked.content.richText?.setDue(DueDate("2026-12-24"), line: 3)
        locked.locked = true
        let plain = Item(content: .text(TextBox(frame: ticked.frame, text: "milk")))
        let board = Board(title: "Home", items: [ticked, plain, locked])
        #expect(board.toDos.map(\.words) == ["tea", "rent"] && board.toDos.map(\.isEditable) == [true, false])
        #expect(board.toDos.map(\.due) == [DueDate("2026-12-24"), nil] && board.toDos[0].boardTitle == "Home")
        #expect(board.toDos[0].id == ToDo.Place(board: board.id, box: CheckBox(item: ticked.id, line: 3)))
    }

    /// More lines than words, as a damaged file can have.
    @Test func boxesWithoutALineAreNotThere() {
        var item = checklist("milk")
        guard case .sticky(var note) = item.content else { return }
        note.formatting = TextFormatting(lines: Array(repeating: TextLine(list: .checklist), count: 9))
        item.content = .sticky(note)
        #expect(Board(title: "t", items: [item]).toDos.map(\.words) == ["milk"])
    }

    @Test func aLineIsFoundAgainAfterOthersHaveComeOrGone() {
        let editor = Editor(board: Board(title: "t", items: [checklist("milk", "eggs", "tea")]))
        let id = editor.board.items[0].id
        let eggs = editor.board.toDos[1]
        editor.updateText(of: id) { $0.setText("bread\nmilk\neggs\ntea", caret: 6) }
        #expect(editor.setTicked(true, eggs))
        #expect(editor.board.toDos.map(\.words) == ["bread", "milk", "tea"])
        #expect(!editor.setTicked(true, eggs), "it is ticked already")
        #expect(editor.setTicked(false, eggs) && editor.board.toDos.count == 4)
        // Of two alike neither is certain.
        editor.updateText(of: id) { $0.setText("tea\nbread\neggs\neggs", caret: 19) }
        #expect(!editor.setTicked(true, eggs) && editor.board.toDos.count == 4)
        editor.selection = [id]
        editor.setLocked(true)
        #expect(!editor.setTicked(true, editor.board.toDos[0]))
        editor.setLocked(false)
        editor.delete()
        #expect(!editor.setTicked(true, eggs))
    }

    // MARK: Many boards

    @Test func onlyBoardsThatHaveChangedAreReadAgain() async throws {
        let shelf = try Shelf()
        defer { shelf.remove() }
        let home = try await shelf.board("Home", checklist("milk", "eggs"))
        let work = try await shelf.board("Work", checklist("report"))
        _ = try await shelf.board("Sketches")
        #expect(words(await shelf.index.list(open: nil)) == ["eggs", "milk", "report"])
        #expect(await shelf.index.readings == 3)
        #expect(words(await shelf.index.list(open: nil)).count == 3)
        #expect(await shelf.index.readings == 3, "nothing has changed")

        var board = try await shelf.library.open(work)
        board.items.append(checklist("call Ann"))
        try await shelf.library.save(board)
        #expect(words(await shelf.index.list(open: nil)) == ["call Ann", "eggs", "milk", "report"])
        #expect(await shelf.index.readings == 4)

        // The board on screen is not read at all.
        board.items = []
        #expect(words(await shelf.index.list(open: board)) == ["eggs", "milk"])
        #expect(await shelf.index.readings == 4)
        try await shelf.library.delete(home)
        #expect(words(await shelf.index.list(open: nil)) == ["call Ann", "report"])
        try await shelf.library.restore(home)
        #expect(await shelf.index.list(open: nil).toDos.count == 4)
    }

    @Test func lockedBoardsAreCountedAndNeverLookedInto() async throws {
        let shelf = try Shelf()
        defer { shelf.remove() }
        _ = try await shelf.board("Home", checklist("milk"))
        let old = try await shelf.board("Diary", checklist("secret"))
        let sealed = try await shelf.board("Payroll", checklist("raise"))
        #expect(await shelf.index.list(open: nil).toDos.count == 3)
        try await shelf.library.setLocked(old, true)
        await shelf.library.hold(sealed)
        _ = try await shelf.library.encrypt(sealed, password: "correct horse")
        // Even while its owner has it open.
        let open = try await shelf.library.open(sealed)
        let list = await shelf.index.list(open: open)
        #expect(words(list) == ["milk"] && list.lockedBoards == 2 && list.unreadableBoards == 0)
        await shelf.library.release(sealed)
        #expect(try await !shelf.library.change(old) { $0 })
        #expect(try await !shelf.library.change(sealed) { $0 })
        let again = ToDoIndex(library: shelf.library)
        #expect(words(await again.list(open: nil)) == ["milk"])
        #expect(await again.readings == 1)
    }

    @Test func aBoardThatCannotBeReadIsMentioned() async throws {
        let shelf = try Shelf()
        defer { shelf.remove() }
        _ = try await shelf.board("Home", checklist("milk"))
        let broken = try await shelf.board("Broken", checklist("eggs"))
        try Data("{".utf8).write(to: shelf.library.packageURL(for: broken).appending(path: "manifest.json"))
        let list = await shelf.index.list(open: nil)
        #expect(words(list) == ["milk"] && list.unreadableBoards == 1)
    }

    @Test func ticksMadeAtOnceOnAClosedBoardAreAllKept() async throws {
        let shelf = try Shelf()
        defer { shelf.remove() }
        let names = (0..<12).map { "line \($0)" }
        let home = try await shelf.board("Home")
        var board = try await shelf.library.open(home)
        board.items = names.map { checklist($0) }
        try await shelf.library.save(board)
        let before = try #require(await shelf.library.info(home)).modified
        let library = shelf.library
        try await withThrowingTaskGroup { group in
            for toDo in board.toDos {
                group.addTask {
                    try await library.change(home) { board in
                        let editor = Editor(board: board)
                        return editor.setTicked(true, toDo) ? editor.board : nil
                    }
                }
            }
            for try await isDone in group { #expect(isDone) }
        }
        #expect(try await library.open(home).toDos.isEmpty)
        #expect(try #require(await library.info(home)).modified > before)
        // Whoever is working on a board is not written over, and nothing to change changes nothing.
        await library.hold(home)
        #expect(try await !library.change(home) { $0 })
        await library.release(home)
        #expect(try await !library.change(home) { _ in nil })
    }

    @Test func aTickMadeInTheListMergesWithAnEditOfAnotherItemMadeElsewhere() async throws {
        let fixture = try SyncFixture()
        let (ipad, mac) = (try fixture.device("ipad"), try fixture.device("mac"))
        let id = try await ipad.newBoard("Plans", "a")
        try await ipad.edit(id) { board in
            var list = checklist("milk", "eggs")
            list.content.richText?.setDue(DueDate("2026-12-24T09:30"), line: 1)
            board.items.append(list)
        }
        try await fixture.settle(ipad, mac)
        let milk = try #require(await ToDoIndex(library: mac.library).list(open: nil).toDos.first)
        let isDone = try await mac.library.change(id) { board in
            let editor = Editor(board: board)
            return editor.setTicked(true, milk) ? editor.board : nil
        }
        #expect(isDone)
        try await ipad.edit(id) { $0.reword("a", "a, reworded") }
        try await fixture.settle(ipad, mac)
        for device in [ipad, mac] {
            let toDos = await ToDoIndex(library: device.library).list(open: nil).toDos
            #expect(toDos.map(\.words) == ["eggs"] && toDos.map(\.due) == [DueDate("2026-12-24T09:30")])
            #expect(try await device.names(id).contains("a, reworded"))
            #expect(try await device.conflicts(id).isEmpty)
        }
    }
}
