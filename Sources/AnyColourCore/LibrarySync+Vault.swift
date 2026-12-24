import Foundation

/// What sync remembers of a board shows what is on it, so it is encrypted along with the board.
extension LibrarySync {
    nonisolated func isEncrypted(_ id: UUID) -> Bool { BoardFiles.isEncrypted(library.packageURL(for: id)) }

    /// Counts a change to an encrypted board, so that a deletion made elsewhere without knowing of it does not hold.
    /// What the change was stays here, and the board is not read.
    func countEdits(of id: UUID) throws {
        let revision = try BoardStore.sealedRevision(of: library.packageURL(for: id))
        var record = state.boards[id] ?? Record(locked: state.catalog.boards[id]?.lock?.value ?? false)
        guard record.sealedRevision != revision else { return }
        state.catalog.noteEdit(of: id, by: state.device)
        record.sealedRevision = revision
        state.boards[id] = record
    }

    /// Whether this device has ever put the board in a shared folder, where it may still be.
    public func hasShared(_ id: UUID) -> Bool { !state.published.isEmpty && state.boards[id] != nil }

    /// The replica of a board, to be kept inside its encrypted package.
    public func replica(of id: UUID) -> Data? { try? Data(contentsOf: replicaURL(id)) }

    /// Deletes everything that shows what is on a board. That it exists is remembered, for the other devices.
    public func forgetContents(of id: UUID) throws {
        guard FileManager.default.fileExists(atPath: Self.stateURL(directory).path) else { return }
        state.forgetContents(of: id)
        try saveState()
        let url = replicaURL(id)
        if FileManager.default.fileExists(atPath: url.path) { try FileManager.default.removeItem(at: url) }
    }

    /// Takes back what was kept in the package, so that sync goes on where it left off.
    public func restore(replica: Data, of id: UUID) throws { try Self.remember(replica, at: replicaURL(id)) }
}

extension LibrarySync.State {
    mutating func forgetContents(of id: UUID) {
        catalog = catalog.hidingDetails(of: [id])
        guard var record = boards[id] else { return }
        (record.revision, record.file, record.size, record.assets) = (nil, "", 0, [])
        boards[id] = record
    }
}
