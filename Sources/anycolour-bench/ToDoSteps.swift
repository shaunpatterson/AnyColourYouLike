import AnyColourCore
import Foundation

/// Opening the To Do list of a full library.
@MainActor
enum ToDoSteps {
    private static let boards = 500
    private static let items = 40
    private static let lists = 4

    static func report() async throws {
        print("\nTo Do on \(boards) boards of \(items) items")
        let root = FileManager.default.temporaryDirectory.appending(path: "bench-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        let library = try Library(root: root.appending(path: "Library"))
        let package = root.appending(path: "Sample.anycolour")
        try await BoardStore(url: package).save(sample())
        for _ in 0..<boards { try await library.importPackage(at: package, folder: nil) }

        // As after a launch: nothing has been read yet.
        let index = ToDoIndex(library: library)
        var found = 0
        await measure("open To Do on \(boards) boards", atMost: 1) { _ in
            found = await index.list(open: nil).toDos.count
        }
        let first = await index.readings
        await measure("open To Do again", atMost: 60) { _ in _ = await index.list(open: nil) }
        let again = await index.readings
        let ids = await library.boards().map(\.id)
        try await measure("tick a line and look again", atMost: 10) { step in
            guard let toDo = await index.list(open: nil).toDos.first(where: { $0.id.board == ids[step] }) else {
                return
            }
            _ = try await library.change(toDo.id.board) { board in
                let editor = Editor(board: board)
                return editor.setTicked(true, toDo) ? editor.board : nil
            }
            _ = await index.list(open: nil)
        }
        print("  \(found) lines; read \(first) boards, then \(again - first), then \(await index.readings - again)")
    }

    /// A small working board, with lists on some of its notes.
    private static func sample() -> Board {
        var board = SampleBoards.mixed(items: items)
        for i in 0..<lists {
            var rich = RichText("book the train\npay the rent\ncall Ann\nbuy paint")
            rich.setList(.checklist, lines: 0...3)
            rich.toggleCheck(line: 0)
            rich.setDue(DueDate(.now, hasTime: false, in: .current).adding(days: i - 1), line: 1)
            var note = Item.Content.sticky(
                Sticky(frame: Rect(x: Double(i) * 240, y: -300, width: 200, height: 200)))
            note.richText = rich
            board.items.append(Item(content: note))
        }
        return board
    }
}
