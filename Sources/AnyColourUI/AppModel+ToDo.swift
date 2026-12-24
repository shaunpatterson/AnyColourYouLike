import AnyColourCanvas
import AnyColourCore
import Foundation

extension AppModel {
    // MARK: To Do

    /// Whether the library is showing the To Do list. A search looks for boards all the same.
    var showsToDos: Bool { filter == .toDo && query.isEmpty }

    func showToDos() {
        (query, filter) = ("", .toDo)
        toDos.sight = .init(isList: true)
    }

    /// Ticks a line on its board, as a tap on its box would, or takes the tick away. Returns whether that was done.
    func setTicked(_ ticked: Bool, _ toDo: ToDo) async -> Bool {
        var isDone = false
        if let editor, editor.board.id == toDo.id.board {
            isDone = editor.setTicked(ticked, toDo)
            await flush()
        } else {
            await attempt {
                isDone = try await library.change(toDo.id.board) { board in
                    let editor = Editor(board: board)
                    return editor.setTicked(ticked, toDo) ? editor.board : nil
                }
            }
        }
        if !isDone, error == nil {
            error = "“\(toDo.words)” could not be changed. Open its board to see what has become of it."
        }
        return isDone
    }

    /// Opens the board of a line and brings the line to the middle of the view.
    func open(_ toDo: ToDo.ID) async {
        if !isOpen(toDo.board) { await open(toDo.board) }
        guard let controller, isOpen(toDo.board) else { return }
        toDos.sight = .init(isList: false)
        guard let item = controller.editor.item(toDo.box.item) else {
            error = "That line is not on the board any more."
            return
        }
        controller.editingItem = nil
        // Seen from far off, a line cannot be read.
        if controller.viewport.zoom < Self.readableZoom { controller.viewport.zoom = 1 }
        reveal(item)
        if let place = BoardRenderer.place(ofCheckBox: toDo.box.line, in: item) {
            centre(on: Point(x: item.bounds.center.x, y: place.y))
        }
        if !controller.editor.board.isVisible(item) {
            controller.editor.selection = []
            error = "That line is on a hidden layer. Show the layer to see it."
        }
    }

    private static let readableZoom = 0.5

    /// Asks for permission when turned on for the first time.
    func turnReminders(on: Bool) async {
        if await toDos.reminders.turn(on: on) { await toDos.update() }
    }

    // MARK: Date and time

    /// Puts today's date into the text being typed, or on the board.
    func insertDate() { insert(words: toDos.clock.words(date: .long, time: .omitted)) }

    /// The same with the time it is now.
    func insertTime() { insert(words: toDos.clock.words(date: .omitted, time: .shortened)) }

    private func insert(words: String) {
        controller?.insertWords(words, around: visibleRect?.center ?? .zero)
    }
}
