import AnyColourCore
import Foundation

/// A host and guests joined by links that hold messages back for as long as they like.
@MainActor
final class Party {
    var isSlow = true { didSet { for link in links { link.flush() } } }
    private let host: CollaborationSession
    private var guests: [CollaborationSession] = []
    private var links: [SlowLink] = []

    init(_ choices: Choices, _ folder: URL) throws {
        let data = Data("picture".utf8)
        let board = choices.board(atMost: 6, assets: [PackageFiles.name(of: data)])
        let home = folder.appending(path: "host")
        try PackageFiles(board, assets: [PackageFiles.name(of: data): data]).put(in: home)
        host = CollaborationSession(hosting: Editor(board: board), store: BoardStore(url: home))
        for i in 0...choices.below(2) {
            let ends = SlowLink.pair()
            links += [ends.0, ends.1]
            let place = folder.appending(path: "guest \(i)")
            guests.append(
                CollaborationSession(
                    joining: ends.0,
                    to: .init(prepare: { _ in BoardStore(url: place) }, open: { Editor(board: $0) })))
            host.admit(ends.1)
        }
        for link in links { link.party = self }
    }

    func act(_ choices: Choices) async {
        let everybody = [host] + guests
        if choices.below(2) == 0, let editor = choices.pick(everybody).editor {
            EditingSteps.take(on: editor, choices)
        } else {
            choices.pick(links).flush(atMost: 1 + choices.below(4))
        }
        for _ in 0..<choices.below(4) { await Task.yield() }
    }

    /// Waits until everybody sees the same.
    func settle() async throws {
        // Only a session that is stuck needs this long, or a machine that has much else to do.
        let patience = ContinuousClock.now + .seconds(30)
        while !isAgreed {
            guard ContinuousClock.now < patience else { throw Broken(complaint) }
            try await Task.sleep(for: .milliseconds(1))
        }
        for session in guests {
            if let board = session.editor?.board { try Checks.canBeKept(board, "after a session") }
        }
    }

    func leave() {
        host.stop()
        for guest in guests { guest.stop() }
    }

    private func shared(_ session: CollaborationSession) -> Board? {
        var board = session.editor?.board
        board?.id = UUID(uuid: UUID_NULL)
        return board
    }

    private func isSame(_ a: Board?, _ b: Board?) -> Bool {
        guard let a, let b else { return a == nil && b == nil }
        return (try? Checks.same(a, b)) ?? false
    }

    private var isAgreed: Bool {
        links.allSatisfy(\.isEmpty)
            && guests.allSatisfy { $0.phase == .joined && isSame(shared($0), shared(host)) }
    }

    private var complaint: String {
        for guest in guests {
            guard let theirs = shared(guest), let mine = shared(host) else {
                return "a guest never got the board: \(guest.endReason ?? "\(guest.phase)")"
            }
            if guest.phase != .joined { return "a guest was sent away: \(guest.endReason ?? "\(guest.phase)")" }
            if !isSame(theirs, mine) {
                return "a guest sees another board: \(Checks.difference(mine, theirs))"
            }
        }
        return "messages were left undelivered"
    }
}

/// One end of a connection inside this process.
@MainActor
private final class SlowLink: CollaborationLink {
    var messageLimit = CollaborationMessage.sizeLimit
    var onMessage: ((Data) -> Void)?
    var onClose: (() -> Void)?
    weak var party: Party?
    private weak var other: SlowLink?
    private var waiting: [Data] = []
    var isEmpty: Bool { waiting.isEmpty }

    static func pair() -> (SlowLink, SlowLink) {
        let (a, b) = (SlowLink(), SlowLink())
        (a.other, b.other) = (b, a)
        return (a, b)
    }

    func send(_ message: Data) {
        waiting.append(message)
        if party?.isSlow == false { flush() }
    }

    func flush(atMost limit: Int = .max) {
        let ready = waiting.prefix(limit)
        waiting.removeFirst(ready.count)
        for message in ready {
            guard let other, message.count <= other.messageLimit else {
                close()
                return
            }
            other.onMessage?(message)
        }
    }

    func close() {
        let end = other
        (other, waiting) = (nil, [])
        end?.onClose?()
    }
}
