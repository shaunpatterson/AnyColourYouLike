import Foundation

/// What `LibrarySync` needs of a library.
extension Library {
    /// Says that a board is about to be read and later written back. Until `release`, sync does not touch its
    /// file, because what it wrote there would be lost.
    public func hold(_ id: UUID) async {
        held[id, default: 0] += 1
        _ = try? await replacing[id]?.value
        if reserved[id] != nil { await withCheckedContinuation { reserved[id]?.append($0) } }
    }

    /// The key of an encrypted board is forgotten once nobody is using it.
    public func release(_ id: UUID) async {
        held[id] = held[id].flatMap { $0 > 1 ? $0 - 1 : nil }
        if held[id] == nil { await stores[id]?.forgetKey() }
    }

    /// Changes the list of boards and folders in one step. `change` is also told which boards are held.
    func updateIndex<T>(_ change: (inout Index, Set<UUID>) -> T) throws -> T {
        let old = index
        let result = change(&index, Set(held.keys))
        guard index != old else { return result }
        do { try writeIndex() } catch {
            index = old
            throw error
        }
        return result
    }

    /// Replaces what is on a board, keeping the old state as a version if the newest is over five minutes old.
    /// Returns the revision that makes, or `nil` if the board is held or is no longer at the given revision.
    func replace(_ board: Board, ifStill revision: String) async throws -> String? {
        guard held[board.id] == nil, replacing[board.id] == nil else { return nil }
        let store = store(for: board.id)
        let date = now()
        let work = Task { try await store.replace(board, ifStill: revision, date: date) }
        replacing[board.id] = work
        defer { finished(work, on: board.id) }
        guard let written = try await work.value else { return nil }
        try setTitle(of: board)
        return written
    }

    /// Lists the title of a board that sync has changed.
    func setTitle(of board: Board) throws {
        try updateIndex { index, _ in
            guard let i = index.boards.firstIndex(where: { $0.id == board.id }) else { return }
            index.boards[i].title = board.title
            // Thumbnails are redrawn when the date changes, but this was not an edit made now.
            index.boards[i].modified += 0.001
        }
    }

    /// Adds a board that arrived from another device.
    func adopt(_ board: Board, as info: BoardInfo) async throws {
        try await store(for: board.id).save(board)
        try updateIndex { index, _ in
            if !index.boards.contains(where: { $0.id == info.id }) { index.boards.append(info) }
        }
    }

    /// Removes the files of a board that is no longer listed.
    func discard(_ id: UUID) {
        stores[id] = nil
        try? FileManager.default.removeItem(at: packageURL(for: id))
    }
}

extension BoardStore {
    var exists: Bool { isLocked || (try? files.exists(BoardFiles.manifest)) == true }

    /// Changes whenever the board on disk does. Cheap, as every board is asked at every sync.
    func revision() throws -> String { try Self.revision(of: files.url(BoardFiles.manifest)) }

    /// The same for an encrypted board, whose key it does not need.
    static func sealedRevision(of package: URL) throws -> String {
        try revision(of: package.appending(path: BoardFiles.manifest + BoardSeal.suffix))
    }

    private static func revision(of url: URL) throws -> String {
        let file = try FileManager.default.attributesOfItem(atPath: url.path)
        guard let date = file[.modificationDate] as? Date, let size = file[.size] as? Int else {
            throw CocoaError(.fileReadUnknown)
        }
        return "\(date.timeIntervalSinceReferenceDate)/\(size)"
    }

    func loadWithRevision() throws -> (board: Board, revision: String) { (try load(), try revision()) }

    func replace(_ board: Board, ifStill old: String, date: Date) throws -> String? {
        guard try revision() == old else { return nil }
        try snapshotIfStale(at: date)
        try save(board)
        return try revision()
    }

    /// Size in bytes of a picture or file, or `nil` if it is not here.
    package func assetSize(_ name: String) -> Int? {
        try? files.url(Self.assetPath(name)).resourceValues(forKeys: [.fileSizeKey]).fileSize
    }
}
