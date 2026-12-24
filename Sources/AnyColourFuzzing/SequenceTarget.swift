import AnyColourCore
import Foundation

/// Sequence diagrams: texts as people and chatbots write them, more or less, and what is done to them after that.
@MainActor
enum SequenceTarget {
    private static let lines = [
        "A->>B: ", "B-->>A: ", "A->>+B: ", "B-->>-A: ", "A->>A: ", "Web App-)C: ", "C--xA: ", "A<<->>B: ",
        "Note over A,B: ",
        "Note right of C: ", "loop ", "alt ", "else ", "opt ", "par ", "and ", "critical ", "option ", "break ",
        "rect rgb(9,99,200)", "end", "activate A", "deactivate A", "participant D as ", "actor E", "autonumber",
        "autonumber 7 3", "title: ", "%% ", "box Us", "create participant F", "destroy F", "link A: ", "oops ", "->>",
        ":",
        "end;A->B: ", "#59;", "wrap:", "<br>", "Note ", "```",
    ]

    static func sequence(_ choices: Choices, _: URL) throws {
        let text =
            (["sequenceDiagram"] + choices.several(upTo: 40) { _ in choices.pick(lines) + choices.maybeWords() })
            .joined(separator: "\n")
        choices.note(text)
        var (diagram, _) = SequenceDiagram.reading(text)
        try comesBack(diagram, "as read")
        guard !diagram.isEmpty else { return }
        let editor = Editor(board: Board(title: ""))
        guard let frame = editor.insert(diagram, choices.pick(SequenceTheme.self), at: choices.point()) else {
            throw Broken("a diagram with somebody in it was not put on the board")
        }
        try choices.several(upTo: 5) { _ in
            byHand(editor, frame, choices)
            try Checks.isSettled(editor, "after a change by hand")
            guard let known = editor.sequence(in: frame) else { return }
            diagram = known.diagram
            try comesBack(diagram, "as it is on the board")
            choices.several(upTo: 6) { _ in change(&diagram, choices) }
            try comesBack(diagram, "after changes in the builder")
            if diagram.isEmpty { return }
            let (before, revision) = (editor.board, editor.revision)
            editor.update(known, to: diagram, choices.pick(SequenceTheme.self), tidied: choices.once(in: 4))
            try Checks.canBeRead(editor.board, "after the builder")
            try Checks.isSettled(editor, "after the builder")
            try Checks.isIndexed(editor, "after the builder")
            // Nothing may have changed.
            if editor.revision == revision { return }
            let after = editor.board
            editor.undo()
            try require(editor.board == before, "more than one step to undo")
            editor.redo()
            try require(editor.board == after, "redoing made another board")
        }
    }

    private static func comesBack(_ diagram: SequenceDiagram, _ moment: String) throws {
        try require(diagram.isSound, "blocks do not close \(moment)")
        let (read, problems) = SequenceDiagram.reading(diagram.text)
        try require(!problems.contains(where: \.isError), "\(problems.map(\.text)) \(moment):\n\(diagram.text)")
        try require(read == diagram, "reads as another diagram \(moment):\n\(diagram.text)\n\(read.text)")
    }

    private static func change(_ diagram: inout SequenceDiagram, _ choices: Choices) {
        let step = diagram.steps.isEmpty ? UUID() : choices.pick(diagram.steps.map(\.id))
        switch choices.below(7) {
        case 0: diagram.move(step, earlier: choices.once(in: 2))
        case 1: diagram.move(step, to: choices.below(diagram.steps.count + 1))
        case 2: diagram.remove(step)
        case 3: diagram.wrap(step, in: choices.pick(SequenceDiagram.Block.self))
        case 4: diagram.addParticipants(choices.words())
        case 5: if let last = diagram.participants.last { diagram.removeParticipant(last.id) }
        default:
            guard let from = diagram.participants.first, let to = diagram.participants.last else { return }
            let words = SequenceDiagram.tidied(choices.words())
            diagram.insert(
                [.init(.message(.init(from: from.id, to: to.id, words: words)))],
                at: choices.below(diagram.steps.count + 1))
        }
    }

    /// Only what is in the frame, or the frame itself.
    private static func byHand(_ editor: Editor, _ frame: UUID, _ choices: Choices) {
        // Undo may have taken all of it away.
        if editor.board.items.isEmpty { return }
        editor.selection = [choices.pick(editor.board.items.map(\.id))]
        switch choices.below(6) {
        case 0: editor.move(by: Point(x: choices.number(-90...90), y: choices.number(-90...90)))
        case 1: if editor.selection != [frame] { editor.delete() }
        case 2: editor.setColor(choices.color())
        case 3: if let id = editor.selection.first { editor.setText(choices.words(), of: id) }
        case 4: editor.duplicate()
        default: editor.undo()
        }
    }
}

private extension Choices {
    func maybeWords() -> String { maybe(words)?.replacing(/[\r\n]/, with: " ") ?? "" }
}
