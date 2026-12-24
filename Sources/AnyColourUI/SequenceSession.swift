import AnyColourCore
import Foundation
import Observation

/// A sequence diagram while somebody builds it, as steps and as text at once.
@MainActor
@Observable
final class SequenceSession {
    typealias Step = SequenceDiagram.Step

    /// The next message, before it is added.
    struct Draft {
        var from = ""
        var to = ""
        var words = ""
        var isDashed = false
    }

    let request: SequenceRequest
    /// Changed through `change`, so that the text follows.
    private(set) var diagram: SequenceDiagram
    /// The same as text. While something in it makes no sense, it is not what `diagram` would write.
    private(set) var text: String
    private(set) var problems: [SequenceProblem] = []
    var theme: SequenceTheme
    /// Whether what was moved and restyled by hand is to be put back.
    var isTidied = false
    var draft = Draft()
    /// The step after which the next goes; `nil` is after all of them.
    private(set) var cursor: UUID?
    private var past: [SequenceDiagram] = []
    /// What was changed last. Typing on in the same place is one step to undo.
    private var lastChange: String?
    private let original: (diagram: SequenceDiagram, theme: SequenceTheme)

    init(_ request: SequenceRequest) {
        self.request = request
        let known = request.known?.diagram ?? SequenceDiagram()
        (diagram, text, theme) = (known, known.text, request.known?.theme ?? .spectrum)
        original = (known, request.known?.theme ?? .spectrum)
        suggest(after: known.steps.last)
    }

    // MARK: State

    var isNew: Bool { request.known == nil }
    var errors: [SequenceProblem] { problems.filter(\.isError) }
    /// Steps cannot be changed while the text says something else.
    var canBuild: Bool { errors.isEmpty }
    var isReady: Bool { canBuild && !diagram.isEmpty }
    var hasChanges: Bool { diagram != original.diagram || theme != original.theme || isTidied || !canBuild }
    var canUndo: Bool { !past.isEmpty }

    /// What the preview shows, in words.
    var summary: String {
        if diagram.isEmpty { return "Nobody takes part yet." }
        let (people, steps) = (diagram.participants.count, diagram.steps.count { $0.kind.isShown })
        return "\(people) \(people == 1 ? "participant" : "participants"), \(steps) \(steps == 1 ? "step" : "steps")"
    }

    /// The diagram as it will be on the board, with what was done to it there by hand.
    var preview: [Item] {
        request.known?.items(of: diagram, theme, tidied: isTidied) ?? diagram.items(theme)
    }

    // MARK: Changing

    /// Changes the diagram. With the same `place` as the time before it is part of the same step to undo.
    func change(in place: String?, _ body: (inout SequenceDiagram) -> Void) {
        guard canBuild else { return }
        var next = diagram
        body(&next)
        adopt(next, place)
        (text, problems) = (diagram.text, [])
    }

    func change(_ body: (inout SequenceDiagram) -> Void) { change(in: nil, body) }

    private func adopt(_ next: SequenceDiagram, _ place: String?) {
        guard next != diagram else { return }
        if place == nil || place != lastChange { past.append(diagram) }
        lastChange = place
        diagram = next
        settle()
    }

    /// Lets go of steps and people that are no longer there.
    private func settle() {
        if let cursor, diagram.place(of: cursor) == nil { self.cursor = nil }
        if diagram.participant(draft.from) == nil { draft.from = diagram.participants.first?.id ?? "" }
        if diagram.participant(draft.to) == nil {
            draft.to = diagram.participants.first { $0.id != draft.from }?.id ?? draft.from
        }
    }

    func undo() {
        guard let before = past.popLast() else { return }
        (diagram, lastChange) = (before, nil)
        (text, problems) = (diagram.text, [])
        settle()
    }

    /// Takes over what was typed as text.
    func type(_ typed: String) {
        guard typed != text else { return }
        text = typed
        var (next, found) = SequenceDiagram.reading(typed)
        next.adoptSteps(of: diagram)
        problems = found
        adopt(next, "text")
    }

    func useExample() {
        guard diagram.isEmpty else { return }
        change { $0 = .example }
        suggest(after: diagram.steps.last)
    }

    // MARK: Adding

    @discardableResult
    func addParticipants(_ names: String) -> Bool {
        var added: [String] = []
        change { added = $0.addParticipants(names) }
        return !added.isEmpty
    }

    private var target: Int { cursor.flatMap(diagram.place).map { $0 + 1 } ?? diagram.steps.count }

    /// The block that the next step goes in, by the step that opens it.
    var blockInUse: (id: UUID, block: SequenceDiagram.Block)? {
        guard let place = diagram.opener(around: target), case .open(let block, _) = diagram.steps[place].kind
        else { return nil }
        return (diagram.steps[place].id, block)
    }

    private func add(_ kinds: [Step.Kind]) -> UUID? {
        let steps = kinds.map { Step($0) }
        let place = target
        change { $0.insert(steps, at: place) }
        guard let first = steps.first, diagram.place(of: first.id) != nil else { return nil }
        cursor = first.id
        return first.id
    }

    @discardableResult
    func addMessage() -> UUID? {
        guard diagram.participant(draft.from) != nil, diagram.participant(draft.to) != nil else { return nil }
        let words = draft.words.trimmingCharacters(in: .whitespacesAndNewlines)
        let kind = Step.Kind.message(.init(from: draft.from, to: draft.to, words: words, isDashed: draft.isDashed))
        guard let id = add([kind]) else { return nil }
        suggest(after: Step(kind))
        return id
    }

    /// A reply most often follows a question, and a question follows a reply.
    private func suggest(after step: Step?) {
        draft.words = ""
        if case .message(let last) = step?.kind, last.from != last.to {
            (draft.from, draft.to, draft.isDashed) = (last.to, last.from, !last.isDashed)
        }
        settle()
    }

    @discardableResult
    func addNote() -> UUID? {
        guard let person = diagram.participant(draft.from) ?? diagram.participants.first else { return nil }
        return add([.note(.init(.over, of: [person.id]))])
    }

    /// The next steps go inside.
    @discardableResult
    func addBlock(_ block: SequenceDiagram.Block) -> UUID? { add([.open(block, words: ""), .close]) }

    /// Begins another part of the block in use, after all that is in it.
    @discardableResult
    func addBranch() -> UUID? {
        guard let block = blockInUse, block.block.branchWord != nil, let opener = diagram.place(of: block.id),
            let end = diagram.closer(of: opener)
        else { return nil }
        cursor = diagram.steps[end - 1].id
        return add([.branch(words: "")])
    }

    /// Goes on after the block in use.
    func leaveBlock() {
        guard let block = blockInUse, let opener = diagram.place(of: block.id), let end = diagram.closer(of: opener)
        else { return }
        cursor = diagram.steps[end].id
    }

    /// Goes on after a step, or after all of them.
    func goOn(after id: UUID?) { cursor = id }

    // MARK: One step

    func set(_ kind: Step.Kind, of id: UUID, typing: Bool) {
        change(in: typing ? "words \(id)" : nil) { diagram in
            if let place = diagram.place(of: id) { diagram.steps[place].kind = kind }
        }
    }

    func remove(_ id: UUID) { change { $0.remove(id) } }

    /// Whether it could be moved is said aloud, as nothing is to be seen otherwise.
    @discardableResult
    func move(_ id: UUID, earlier: Bool) -> Bool {
        var hasMoved = false
        change { hasMoved = $0.move(id, earlier: earlier) }
        return hasMoved
    }

    /// As a list tells of a drag.
    func move(from: IndexSet, to target: Int) {
        guard let place = from.first, diagram.steps.indices.contains(place) else { return }
        let id = diagram.steps[place].id
        change { $0.move(id, to: target) }
    }

    func moveParticipant(from: IndexSet, to target: Int) {
        guard let place = from.first else { return }
        change { diagram in
            let person = diagram.participants.remove(at: place)
            diagram.participants.insert(person, at: target > place ? target - 1 : target)
        }
    }
}

extension SequenceDiagram.Step.Kind {
    /// Whether it is to be seen in the diagram, or only divides or ends something.
    var isShown: Bool {
        switch self {
        case .message, .note: true
        default: false
        }
    }
}
