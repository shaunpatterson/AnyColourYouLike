import Foundation
import Observation

/// A reliable, ordered connection to one other device, carrying whole messages.
@MainActor
public protocol CollaborationLink: AnyObject {
    /// Longest message to accept from the other end.
    var messageLimit: Int { get set }
    var onMessage: ((Data) -> Void)? { get set }
    var onClose: (() -> Void)? { get set }
    /// Once it has closed: what to tell somebody who was still joining, if anything is known.
    var problem: String? { get }
    func send(_ message: Data)
    /// Delivers what has been sent, then disconnects.
    func close()
}

public extension CollaborationLink {
    var problem: String? { nil }
}

/// Keeps a board the same on several devices. One of them hosts: the others connect to it, and it
/// passes each one's changes on to the rest.
@MainActor
@Observable
public final class CollaborationSession {
    public enum Phase: Equatable, Sendable { case hosting, joining, joined, ended }

    /// Where a guest's app keeps the board it is joining.
    public struct Destination {
        /// Called once, with the board's title, for somewhere to put its pictures and files.
        var prepare: (String) async throws -> BoardStore
        /// Called once the whole board has arrived, to save and show it.
        var open: (Board) async throws -> Editor

        public init(
            prepare: @escaping (String) async throws -> BoardStore, open: @escaping (Board) async throws -> Editor
        ) {
            (self.prepare, self.open) = (prepare, open)
        }
    }

    final class Peer {
        let link: any CollaborationLink
        var joined: Bool
        /// Files the other end is known to have.
        var known: Set<String> = []

        init(_ link: any CollaborationLink, joined: Bool) {
            (self.link, self.joined) = (link, joined)
        }
    }

    /// Guests a host takes at once.
    public static let guestLimit = 16
    /// Roughly how much of a board goes into one message.
    private static let partSize = 8 * 1_024 * 1_024

    public internal(set) var phase: Phase
    public internal(set) var participants = 1
    /// What others type to join, for the host to show.
    public var passcode: String?
    /// The port others reach the board at when they type an address, once it is open.
    public var port: UInt16?
    /// Why the session ended, when that was not this person's choice.
    public private(set) var endReason: String?
    /// The shared board; `nil` until a guest has received it.
    public internal(set) var editor: Editor?
    /// Called with each picture or file that arrives.
    @ObservationIgnored public var onAsset: ((String, Data) -> Void)?
    /// Called when something could not be shared but the session carries on.
    @ObservationIgnored public var onProblem: ((String) -> Void)?

    public let isHost: Bool
    let destination: Destination?
    @ObservationIgnored var document: CollaborationDocument
    /// The board as it was when `document` and the screen last agreed.
    @ObservationIgnored var base: Board?
    /// Whether the board shown differs from what the replicas agree on, as when a line is still attached to something
    /// that was deleted. A change made here can end that, and the others would see so but this device would not.
    @ObservationIgnored var isAdjusted = false
    @ObservationIgnored var store: BoardStore?
    @ObservationIgnored var title = ""
    @ObservationIgnored var peers: [Peer] = []
    @ObservationIgnored private var endings: [() -> Void] = []
    @ObservationIgnored private var inbox: Task<Void, Never>?
    @ObservationIgnored private var outbox: Task<Void, Never>?

    /// Shares the board open in `editor`, whose files are in `store`.
    public init(hosting editor: Editor, store: BoardStore) {
        isHost = true
        destination = nil
        phase = .hosting
        document = CollaborationDocument(sharing: editor.board)
        (self.editor, self.store, base) = (editor, store, editor.board)
        watch()
    }

    /// Joins the board shared by whoever is at the other end of `link`.
    public init(joining link: any CollaborationLink, to destination: Destination) {
        isHost = false
        self.destination = destination
        phase = .joining
        document = CollaborationDocument()
        let host = Peer(link, joined: true)
        listen(to: host)
        post(.hello(version: CollaborationMessage.version), to: host)
    }

    /// Takes a new connection to a host. It gets the board once it has greeted.
    public func admit(_ link: any CollaborationLink) {
        guard isHost, phase == .hosting, peers.count < Self.guestLimit else {
            link.close()
            return
        }
        link.messageLimit = CollaborationMessage.greetingLimit
        listen(to: Peer(link, joined: false))
    }

    /// Runs `work` when the session is over.
    public func whenEnded(_ work: @escaping () -> Void) { endings.append(work) }

    /// Tells the others what has changed here since last time.
    public func publish() {
        guard phase == .hosting || phase == .joined, let editor, let base, base != editor.board else { return }
        let changes = document.record(from: base, to: editor.board)
        self.base = editor.board
        guard let changes else { return }
        for peer in peers where peer.joined { send(changes, to: peer) }
        if isAdjusted { catchUp() }
    }

    /// Shows what the replicas agree on.
    func catchUp() {
        guard let editor else { return }
        let agreed = document.board(keeping: editor.board)
        editor.integrate(agreed)
        base = editor.board
        isAdjusted = base != agreed
    }

    /// Stops sharing, or leaves. Changes already made here are sent first.
    public func stop() {
        publish()
        for peer in peers where peer.joined { post(.bye, to: peer) }
        finish(nil)
    }

    func finish(_ reason: String?) {
        guard phase != .ended else { return }
        phase = .ended
        endReason = reason
        participants = 1
        let links = peers.map(\.link)
        peers = []
        outbound { for link in links { link.close() } }
        for work in endings { work() }
        endings = []
    }

    func watch() {
        guard let editor else { return }
        withObservationTracking {
            _ = editor.revision
        } onChange: { [weak self] in
            Task { @MainActor in
                guard let self, self.phase != .ended else { return }
                self.publish()
                self.watch()
            }
        }
    }

    private func listen(to peer: Peer) {
        peers.append(peer)
        peer.link.onMessage = { [weak self, weak peer] data in
            self?.inbound { if let peer { await self?.handle(data, from: peer) } }
        }
        // Queued behind the messages, so that a goodbye is read before the hang-up.
        peer.link.onClose = { [weak self, weak peer] in
            self?.inbound { if let peer { self?.lost(peer) } }
        }
    }

    // MARK: Queues

    /// Messages are handled one at a time, in the order they came: some need the disk.
    private func inbound(_ work: @escaping @MainActor () async -> Void) {
        let previous = inbox
        inbox = Task {
            await previous?.value
            await work()
        }
    }

    /// And sent in the order they were posted, each file ahead of the items that show it.
    private func outbound(_ work: @escaping @MainActor () async -> Void) {
        let previous = outbox
        outbox = Task {
            await previous?.value
            await work()
        }
    }

    func post(_ message: CollaborationMessage, to peer: Peer) {
        outbound { self.transmit(message, to: peer) }
    }

    func send(_ changes: CollaborationState, to peer: Peer) {
        let files = changes.assets.subtracting(peer.known)
        peer.known.formUnion(files)
        outbound {
            for name in files {
                // A file missing here is missing for the others too.
                guard let data = try? await self.store?.asset(name) else { continue }
                self.transmit(.asset(data), to: peer)
            }
            for part in changes.parts(of: Self.partSize) { self.transmit(.changes(part), to: peer) }
        }
    }

    private func transmit(_ message: CollaborationMessage, to peer: Peer) {
        do {
            let data = try message.encoded()
            guard data.count <= CollaborationMessage.sizeLimit else {
                onProblem?("Something on this board is too large to share.")
                return
            }
            peer.link.send(data)
        } catch {
            onProblem?("Part of this board could not be shared.")
        }
    }
}
