import AnyColourCore
import Foundation

/// Boards worked on by several people at once.
@MainActor
enum SharingTargets {
    // MARK: Messages

    /// A stranger's message, all the way onto a board and back out again.
    static func wire(_ choices: Choices, _ folder: URL) async throws {
        let host = CollaborationDocument(sharing: choices.board(), peer: choices.uuid())
        var guest = CollaborationDocument(peer: choices.uuid())
        guest.merge(host.state)
        let blank = Board(title: "")
        let (old, editor) = (guest.board(keeping: blank), Editor(board: guest.board(keeping: blank)))
        choices.several(upTo: 4) { _ in EditingSteps.take(on: editor, choices) }
        let changes = guest.record(from: old, to: editor.board) ?? guest.state
        let bytes = try damagedMessage(changes, choices)
        guard let message = CollaborationMessage(bytes) else { return }
        guard case .changes(let received) = message, host.canFollow(received) else {
            _ = try message.encoded()
            return
        }
        choices.note("accepted: \(bytes.dropFirst().text)")
        try joinsInAnyOrder(host.state, changes, received)
        try await takeIn(received, by: host, choices, folder)
    }

    private static func damagedMessage(_ changes: CollaborationState, _ choices: Choices) throws -> Data {
        let plain: CollaborationMessage =
            switch choices.below(12) {
            case 1: .hello(version: choices.below(3))
            case 2: .welcome(title: choices.words())
            case 3: .participants(choices.below(9))
            default: .changes(changes)
            }
        let whole = try plain.encoded()
        if choices.once(in: 10) { return choices.damagedBytes(whole) }
        return whole.prefix(1) + (try choices.damaged(Data(whole.dropFirst())))
    }

    private static func joinsInAnyOrder(_ parts: CollaborationState...) throws {
        var (forwards, backwards) = (CollaborationState(), CollaborationState())
        for part in parts { forwards.join(part) }
        for part in parts.reversed() { backwards.join(part) }
        try require(forwards == backwards, "the order in which changes arrive matters")
        let once = forwards
        for part in parts { forwards.join(part) }
        try require(forwards == once, "changes that arrive twice count twice")
    }

    /// What was let in must not stop this device from saving the board, going on with it or being understood itself.
    private static func takeIn(
        _ received: CollaborationState, by host: CollaborationDocument, _ choices: Choices, _ folder: URL
    ) async throws {
        var document = host
        document.merge(received)
        let editor = Editor(board: document.board(keeping: Board(title: "")))
        editor.integrate(document.board(keeping: editor.board))
        try Checks.canBeKept(editor.board, "after a stranger's change")
        try Checks.isSettled(editor, "after a stranger's change")
        try await Checks.survivesSaving(editor.board, choices, in: folder)
        let old = editor.board
        editor.change { $0.items.append(Item(content: .sticky(Sticky(frame: Rect(x: 0, y: 0, width: 9, height: 9))))) }
        guard let mine = document.record(from: old, to: editor.board) else { return }
        for state in [mine, document.state] {
            let sent = try CollaborationMessage.changes(state).encoded()
            try require(CollaborationMessage(sent) != nil, "after a stranger's change others refuse this device's own")
        }
    }

    // MARK: Replicas

    /// People editing at the same time, whose changes cross.
    static func replicas(_ choices: Choices, _: URL) throws {
        var people = [Replica(sharing: choices.board(atMost: 6), peer: choices.uuid())]
        for _ in 0...choices.below(2) { people.append(Replica(joining: people[0], peer: choices.uuid())) }
        choices.several(upTo: 24) { _ in
            let who = choices.below(people.count)
            if choices.below(3) == 0 {
                EditingSteps.take(on: people[who].editor, choices)
                people[who].note()
            } else {
                pass(from: who, to: choices.below(people.count), &people)
            }
        }
        // A round tells everybody what each has done, and another what they made of it.
        for _ in 0..<4 {
            for a in people.indices { for b in people.indices { pass(from: a, to: b, &people) } }
        }
        for person in people {
            try Checks.canBeKept(person.editor.board, "after working together")
            try Checks.isSettled(person.editor, "after working together")
            try require(
                try Checks.same(person.shared, people[0].shared),
                "two people see different boards: \(Checks.difference(people[0].shared, person.shared))")
        }
    }

    private static func pass(from a: Int, to b: Int, _ people: inout [Replica]) {
        guard a != b else { return }
        people[a].note()
        let changes = people[a].document.state
        people[b].receive(changes)
    }

    // MARK: Whole sessions

    /// The real thing, but for the network.
    static func session(_ choices: Choices, _ folder: URL) async throws {
        let party = try Party(choices, folder)
        await choices.several(upTo: 20) { await party.act(choices) }
        party.isSlow = false
        try await party.settle()
        party.leave()
    }
}

/// One participant, doing what `CollaborationSession` does.
private struct Replica {
    var document: CollaborationDocument
    let editor: Editor
    private var base: Board

    init(sharing board: Board, peer: UUID) {
        (document, editor) = (CollaborationDocument(sharing: board, peer: peer), Editor(board: board))
        base = board
    }

    init(joining host: Self, peer: UUID) {
        document = CollaborationDocument(peer: peer)
        document.merge(host.document.state)
        let board = document.board(keeping: Board(title: ""))
        (editor, base) = (Editor(board: board), board)
    }

    mutating func note() {
        _ = document.record(from: base, to: editor.board)
        base = editor.board
    }

    mutating func receive(_ changes: CollaborationState) {
        note()
        document.merge(changes)
        editor.integrate(document.board(keeping: editor.board))
        base = editor.board
    }

    /// Everything that has to be the same everywhere; the board's identifier is each device's own.
    var shared: Board {
        var board = editor.board
        board.id = UUID(uuid: UUID_NULL)
        return board
    }
}
