import Foundation

/// What a session does with what it hears.
extension CollaborationSession {
    func handle(_ data: Data, from peer: Peer) async {
        guard phase != .ended, peers.contains(where: { $0 === peer }) else { return }
        guard let message = CollaborationMessage(data), isPlausible(message) else {
            drop(peer, because: "The other device sent something unreadable.")
            return
        }
        if isHost {
            await handle(message, fromGuest: peer)
        } else {
            await handle(message, fromHost: peer)
        }
    }

    private func isPlausible(_ message: CollaborationMessage) -> Bool {
        if case .changes(let changes) = message { document.canFollow(changes) } else { true }
    }

    private func handle(_ message: CollaborationMessage, fromGuest peer: Peer) async {
        switch message {
        case .hello(CollaborationMessage.version) where !peer.joined: welcome(peer)
        case .asset(let data) where peer.joined: await keep(data, from: peer)
        case .changes(let changes) where peer.joined: apply(changes, from: peer)
        default: drop(peer, because: "")
        }
    }

    private func handle(_ message: CollaborationMessage, fromHost host: Peer) async {
        switch message {
        case .welcome(let title) where store == nil: await prepare(title)
        case .asset(let data) where store != nil: await keep(data, from: host)
        case .changes(let changes) where store != nil: apply(changes, from: host)
        case .ready where store != nil && editor == nil: await open()
        case .participants(let count): participants = count
        case .bye: finish("The host stopped sharing.")
        default: finish("The host could not be understood. Check that both devices have the same version.")
        }
    }

    private func welcome(_ peer: Peer) {
        guard let editor else { return }
        publish()
        peer.joined = true
        peer.link.messageLimit = CollaborationMessage.sizeLimit
        post(.welcome(title: editor.board.title), to: peer)
        send(document.state, to: peer)
        post(.ready, to: peer)
        countParticipants()
    }

    private func prepare(_ title: String) async {
        do {
            self.title = title
            store = try await destination?.prepare(title)
        } catch {
            finish("The board could not be saved on this device.")
        }
    }

    private func open() async {
        guard let destination else { return }
        do {
            let agreed = document.board(keeping: Board(title: title))
            var board = agreed
            Editor.followUp(&board, from: BoardIndex([]))
            isAdjusted = board != agreed
            let opened = try await destination.open(board)
            guard phase == .joining else { return }
            board.id = opened.board.id
            (editor, base, phase) = (opened, board, .joined)
            publish()
            watch()
        } catch {
            finish("The board could not be opened on this device.")
        }
    }

    private func keep(_ data: Data, from peer: Peer) async {
        do {
            // The name is worked out here from the bytes, never taken from the other end.
            guard let name = try await store?.addAsset(data) else { return }
            peer.known.insert(name)
            onAsset?(name, data)
        } catch {
            onProblem?("A shared file could not be saved.")
        }
    }

    private func apply(_ changes: CollaborationState, from peer: Peer) {
        // Changes made here and not yet noted would otherwise be written over.
        publish()
        document.merge(changes)
        catchUp()
        guard isHost else { return }
        for other in peers where other.joined && other !== peer { send(changes, to: other) }
    }

    func lost(_ peer: Peer) {
        guard peers.contains(where: { $0 === peer }) else { return }
        drop(
            peer,
            because: phase == .joining
                ? peer.link.problem ?? "Could not join. Check the code, and that both devices are on the same network."
                : "The connection to the host was lost.")
    }

    /// Disconnects a guest; for a guest, losing the host ends the session.
    private func drop(_ peer: Peer, because reason: String) {
        guard isHost else {
            finish(reason)
            return
        }
        peer.link.close()
        peers.removeAll { $0 === peer }
        if peer.joined { countParticipants() }
    }

    private func countParticipants() {
        participants = 1 + peers.count(where: \.joined)
        for peer in peers where peer.joined { post(.participants(participants), to: peer) }
    }
}
