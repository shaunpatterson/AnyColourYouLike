import AnyColourCore
import Foundation

/// A new board with examples on it, worked on in any way before they are cleared away.
@MainActor
enum ExamplesTarget {
    static func examples(_ choices: Choices, _ folder: URL) async throws {
        let template = choices.pick(Templates.all)
        let (board, ids) = template.fill(Board(title: ""))
        let controller = CanvasController(editor: Editor(board: board))
        let editor = controller.editor
        controller.examples = Examples(ids, on: editor.board)
        let made = Dictionary(uniqueKeysWithValues: editor.board.items.map { ($0.id, $0) })
        choices.note("\(template.id) with \(ids.count) examples")
        var time = 0.0
        choices.several(upTo: 10) { _ in
            switch choices.below(4) {
            case 0: _ = PointerSteps.take(on: controller, choices, &time)
            case 1: editor.selection = Set([choices.pick(board.items).id])
            case 2: connect(editor, choices)
            default: EditingSteps.take(on: editor, choices)
            }
        }
        controller.pointerUp(at: .zero, time: time)
        controller.editingItem = nil
        controller.finishNeatening()
        editor.endTransaction()
        let before = editor.board
        // There is no other way to clear them than to answer the question.
        guard controller.offersToClearExamples else { return }
        controller.clearExamples()
        try clears(before, editor.board, examples: ids, as: made)
        try require(!controller.offersToClearExamples, "clearing the examples is offered again")
        try Checks.canBeRead(editor.board, "without examples")
        try Checks.isSettled(editor, "without examples")
        try await Checks.survivesSaving(editor.board, choices, in: folder)
        guard editor.board != before else { return }
        editor.undo()
        try require(editor.board == before, "undo did not bring the examples back")
        try require(controller.offersToClearExamples, "undo did not bring the question back")
        editor.redo()
        try require(!controller.offersToClearExamples, "clearing them again asks again")
    }

    /// A line or note of the person's own that leans on an example.
    private static func connect(_ editor: Editor, _ choices: Choices) {
        guard !editor.board.items.isEmpty else { return }
        let target = choices.pick(editor.board.items)
        if target.isContainer, choices.once(in: 2) {
            var note = Item(id: choices.uuid(), content: .sticky(Sticky(frame: target.frame.insetBy(20), text: "mine")))
            note.meta.container = target.id
            editor.change { $0.items.append(note) }
        } else {
            editor.insert(.connector(choices.connector(among: editor.board.items)))
        }
    }

    private static func clears(_ before: Board, _ after: Board, examples: Set<UUID>, as made: [UUID: Item]) throws {
        let left = Dictionary(uniqueKeysWithValues: after.items.map { ($0.id, $0) })
        for item in before.items {
            guard let now = left[item.id] else {
                try require(
                    examples.contains(item.id), "something of the person's own was cleared: \(Checks.kind(item))")
                let isUntouched = item.isConnector || item == made[item.id]
                try require(isUntouched, "an example that was changed was cleared: \(Checks.kind(item))")
                continue
            }
            let isOwn = !examples.contains(item.id)
            try require(!isOwn || now == item, "clearing examples changed a \(Checks.kind(item)) of the person's own")
            let isTouched = !item.isConnector && item != made[item.id]
            try require(!isTouched || now == item, "clearing examples changed one that was worked on")
        }
        let order = before.items.map(\.id).filter { left[$0] != nil }
        try require(order == after.items.map(\.id), "clearing examples changed the order")
        // An example that nothing leans on goes.
        let used = Set(before.items.flatMap(uses))
        for item in after.items where examples.contains(item.id) && !item.isConnector && item == made[item.id] {
            try require(used.contains(item.id), "an example nobody uses was left: \(Checks.kind(item))")
        }
    }

    private static func uses(_ item: Item) -> [UUID] {
        var ends: [UUID?] = [item.meta.container, item.meta.cell?.table]
        if case .connector(let line) = item.content { ends += [line.start.item, line.end.item] }
        return ends.compactMap(\.self)
    }
}
