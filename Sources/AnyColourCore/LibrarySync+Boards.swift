import Foundation

/// Bringing the contents of boards together.
extension LibrarySync {
    /// A board and its replica, which agree with each other.
    struct Working {
        var document: CollaborationDocument
        var record: Record
        /// `nil` if the board is not on this device yet.
        var board: Board?
    }

    private struct Incoming {
        var device: UUID
        var file: String
        var edits: OfflineEdits
    }

    /// How often to start again when a board changes while it is being merged.
    private static let attempts = 3

    // MARK: This device's changes

    /// Writes down what has changed on this device since the last sync.
    func captureAll() async {
        for info in await library.index.boards {
            do {
                if isEncrypted(info.id) {
                    try countEdits(of: info.id)
                    continue
                }
                let revision = try await library.store(for: info.id).revision()
                if state.boards[info.id]?.revision != revision { _ = try await capture(info.id) }
            } catch {
                note("“\(info.title)” could not be read, so its changes were not synced.")
            }
        }
    }

    private func capture(_ id: UUID) async throws -> Working {
        let (board, revision) = try await library.store(for: id).loadWithRevision()
        var record = state.boards[id] ?? Record()
        let device = state.device
        var document: CollaborationDocument
        if let stored = replica(id, record) {
            document = stored
            let isKept = !record.file.isEmpty
            guard document.record(from: document.board(keeping: board), to: board) != nil || !isKept else {
                record.revision = revision
                state.boards[id] = record
                return Working(document: document, record: record, board: board)
            }
        } else {
            document = CollaborationDocument(sharing: board, peer: device, after: record.seen.clocks[device] ?? 0)
        }
        // First, so that a crash after the replica is written cannot leave an edit that a deletion
        // elsewhere has not been told about.
        state.catalog.noteEdit(of: id, by: device)
        try saveState()
        record.seen.clocks[device] = document.clock
        record.revision = revision
        try remember(document, in: &record, for: id)
        return Working(document: document, record: record, board: board)
    }

    private func replica(_ id: UUID, _ record: Record) -> CollaborationDocument? {
        guard state.boards[id] != nil, let data = try? Data(contentsOf: replicaURL(id)),
            let json = try? SyncFile.unpack(data),
            let saved = try? JSONDecoder().decode(CollaborationState.self, from: json)
        else { return nil }
        var document = CollaborationDocument(peer: state.device)
        document.merge(saved)
        document.clock = max(document.clock, record.seen.clocks[state.device] ?? 0)
        return document
    }

    private func remember(_ document: CollaborationDocument, in record: inout Record, for id: UUID) throws {
        let data = try SyncFile.pack(document.state)
        try Self.remember(data, at: replicaURL(id))
        (record.file, record.size) = (BoardStore.hash(data), data.count)
        record.assets = document.state.assets.sorted()
        record.isSendable = CollaborationCheck.isSafe(document.state)
        state.boards[id] = record
    }

    // MARK: Everybody's changes

    func mergeBoards(from others: [Other], in folder: SyncFolder, screen: SyncScreen) async {
        let listed = Set(await library.index.boards.map(\.id))
        for (id, entry) in state.catalog.boards where !entry.isPurged && !isEncrypted(id) {
            let known = state.boards[id]
            let copies = others.compactMap { other in
                other.index.boards[id].flatMap { known?.merged[other.device] == $0.file ? nil : (other.device, $0) }
            }
            // Boards that nobody has put in the folder, because they are locked, are not waited for.
            guard !copies.isEmpty || (known != nil && !listed.contains(id)) else { continue }
            do {
                var incoming: [Incoming] = []
                for (device, copy) in copies {
                    if let next = try await fetch(copy, of: device, for: id, from: folder) { incoming.append(next) }
                }
                guard !incoming.isEmpty || known != nil else { continue }
                try await merge(incoming, into: id, isListed: listed.contains(id), screen: screen)
            } catch {
                note("A board could not be brought up to date: \(error.localizedDescription)")
            }
        }
    }

    /// Another device's side of a board, once all of it has arrived.
    private func fetch(_ copy: SyncCopy, of device: UUID, for id: UUID, from folder: SyncFolder) async throws
        -> Incoming?
    {
        guard case .data(let data) = try await folder.read("\(Self.devices)/\(device.uuidString)/\(copy.file).board")
        else {
            report.waiting += 1
            return nil
        }
        let changes: CollaborationState
        do { changes = try SyncFile.state(in: data, named: copy.file) } catch {
            note(unreadable: error)
            return nil
        }
        let store = await library.store(for: id)
        var hasAll = true
        // A board cannot be opened without its pictures, so it waits for them.
        for name in changes.assets.sorted() where await store.assetSize(name) == nil {
            guard case .data(let bytes) = try await folder.read("\(Self.assets)/\(name).bin") else {
                report.waiting += 1
                hasAll = false
                continue
            }
            if BoardStore.hash(bytes) == name {
                _ = try await store.addAsset(bytes)
            } else {
                note(unreadable: SyncFile.Failure.damaged)
                hasAll = false
            }
        }
        guard hasAll else { return nil }
        let edits = OfflineEdits(state: changes, seen: copy.seen, overruled: Set(copy.overruled))
        return Incoming(device: device, file: copy.file, edits: edits)
    }

    private func merge(_ incoming: [Incoming], into id: UUID, isListed: Bool, screen: SyncScreen) async throws {
        let store = await library.store(for: id)
        var kept: [Board] = []
        for _ in 0..<Self.attempts {
            let isHere = await store.exists
            // Deleted for good a moment ago. The next sync passes that on.
            if !isHere, state.boards[id] != nil { return }
            var work =
                isHere
                ? try await capture(id)
                : Working(document: CollaborationDocument(peer: state.device), record: Record(), board: nil)
            let old = work.document.state
            let losers = Self.join(incoming, into: &work, id: id)
            let merged = Self.settle(&work.document, id: id)
            for (label, board) in losers where !kept.contains(board) {
                kept.append(board)
                let name = "\(label), \(library.now().formatted(date: .abbreviated, time: .shortened))"
                try await store.keep(board, label: name, date: library.now())
            }
            guard let revision = try await put(merged, over: work, isListed: isListed, screen: screen) else { continue }
            work.record.revision = revision
            work.record.seen.clocks[state.device] = work.document.clock
            if old != work.document.state || work.record.file.isEmpty {
                try remember(work.document, in: &work.record, for: id)
            }
            state.boards[id] = work.record
            return
        }
        // It is being worked on right now. The next sync will find it quieter.
        report.waiting += 1
    }

    /// Takes in the other devices' changes, returning what the board looked like on the side that lost,
    /// wherever two devices had changed the same thing.
    private static func join(
        _ incoming: [Incoming], into work: inout Working, id: UUID
    ) -> [(label: String, board: Board)] {
        let blank = Board(id: id, title: "")
        var losers: [(String, Board)] = []
        for next in incoming {
            let mine = work.document
            let outcome = work.document.merge(next.edits, knowing: work.record.seen)
            if outcome.mineLost { losers.append(("Sync Conflict: This Device", mine.board(keeping: blank))) }
            if outcome.theirsLost {
                var theirs = CollaborationDocument(peer: next.device)
                theirs.merge(next.edits.state)
                losers.append(("Sync Conflict: Other Device", theirs.board(keeping: blank)))
            }
            work.record.overruled.formUnion(next.edits.overruled.union(outcome.overruled))
            work.record.seen.join(next.edits.seen)
            work.record.merged[next.device] = next.file
        }
        return losers
    }

    /// The board that `document` describes, with connectors attached to where things are now.
    private static func settle(_ document: inout CollaborationDocument, id: UUID) -> Board {
        let loose = document.board(keeping: Board(id: id, title: ""))
        var board = loose
        Editor.followUp(&board, from: BoardIndex([]))
        _ = document.record(from: loose, to: board)
        return board
    }

    /// Makes `merged` the board on this device. Returns the revision of its file, or `nil` if the board has
    /// changed in the meantime.
    private func put(_ merged: Board, over work: Working, isListed: Bool, screen: SyncScreen) async throws -> String? {
        let store = await library.store(for: merged.id)
        guard isListed, let old = work.board, let revision = work.record.revision else {
            try await library.adopt(merged, as: state.catalog.info(for: merged.id, titled: merged.title))
            return try await store.revision()
        }
        if merged == old { return revision }
        switch await screen.show(merged, old) {
        case .notOpen: return try await library.replace(merged, ifStill: revision)
        case .changed: return nil
        case .taken:
            // More may have been drawn since. That is not in the replica, so the next sync has to notice it.
            let saved = try await store.loadWithRevision()
            return saved.board == merged ? saved.revision : nil
        }
    }
}
