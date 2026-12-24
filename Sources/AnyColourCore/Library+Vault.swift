import Foundation

/// A vault whose key is at hand.
struct OpenVault: Sendable {
    let vault: BoardVault
    let key: BoardKey

    init(_ vault: BoardVault, key: BoardKey) { (self.vault, self.key) = (vault, key) }

    init(_ key: BoardKey, password: String, board: UUID) throws {
        self.init(try BoardVault(key, password: password, board: board), key: key)
    }
}

/// Encrypted boards. `hold` a board before unlocking it, and `release` it to lock it again.
extension Library {
    public static let shortestPassword = BoardVault.shortestPassword

    public func info(_ id: UUID) -> BoardInfo? { index.boards.first { $0.id == id } }

    /// The key of a board that is unlocked.
    public func key(of id: UUID) async -> BoardKey? { await store(for: id).key }

    /// Lets the board be read and changed until it is released.
    @discardableResult
    public func unlock(_ id: UUID, password: String) async throws -> BoardKey {
        let key = try await store(for: id).unlock(password: password)
        try await settle(id)
        return key
    }

    public func unlock(_ id: UUID, with key: BoardKey) async throws {
        try await store(for: id).unlock(with: key)
        try await settle(id)
    }

    private func settle(_ id: UUID) async throws {
        guard info(id)?.isUnsettled == true else { return }
        try await store(for: id).settle(as: id)
        try edit(id) { $0.isUnsettled = nil }
    }

    /// Encrypts everything about a board but its title, along with `replica`, which sync keeps of it.
    ///
    /// `isClean` is false if the readable files could not be deleted, or the list of boards still has the tags. Both
    /// are put right when the app next starts, and the board is encrypted all the same.
    public func encrypt(
        _ id: UUID, password: String, replica: Data? = nil
    ) async throws -> (key: BoardKey, isClean: Bool) {
        guard let info = info(id) else { throw CocoaError(.fileNoSuchFile) }
        let details = BoardDetails(tags: info.tags, replica: replica)
        let (key, old) = try await store(for: id).encrypt(password: password, details: details, watcher: watcher)
        // First, as the board is encrypted whether or not the list can be written.
        let isDeleted = (try? FileManager.default.removeItem(at: old)) != nil
        watcher(.deletedOld)
        let isListed = (try? edit(id) { ($0.locked, $0.encrypted, $0.tags) = (true, true, nil) }) != nil
        watcher(.listed)
        return (key, isDeleted && isListed)
    }

    /// What sync remembered of an unlocked board when it was encrypted.
    public func replica(of id: UUID) async throws -> Data? { try await store(for: id).details().replica }

    /// Turns an unlocked board back into one that anybody can open.
    public func decrypt(_ id: UUID) async throws {
        let store = store(for: id)
        let tags = try await store.details().tags
        // Before the board changes, because afterwards nothing else would remember them.
        try edit(id) { $0.tags = tags }
        watcher(.listed)
        let old: URL
        do { old = try await store.decrypt(watcher: watcher) } catch {
            try edit(id) { $0.tags = nil }
            throw error
        }
        // It is readable now, whether or not the list can be written.
        try? edit(id) { ($0.locked, $0.encrypted, $0.encryptionOffered) = (nil, nil, nil) }
        watcher(.listed)
        // Nothing in it can be read. If this fails, it is deleted when the app next starts.
        try? FileManager.default.removeItem(at: old)
        watcher(.deletedOld)
    }

    /// Changes the password of an unlocked board, and its key. Copies made earlier keep the old ones.
    @discardableResult
    public func changePassword(_ id: UUID, to password: String) async throws -> BoardKey {
        let (key, old) = try await store(for: id).changePassword(to: password, watcher: watcher)
        // Encrypted too. If this fails, it is deleted when the app next starts.
        try? FileManager.default.removeItem(at: old)
        watcher(.deletedOld)
        return key
    }

    public func noteEncryptionOffered(_ id: UUID) throws { try edit(id) { $0.encryptionOffered = true } }

    /// The means to make a copy of `source`, called `board`, that has the same password. `nil` if it has none.
    func sharedVault(of source: BoardStore, for board: UUID) async throws -> OpenVault? {
        guard let key = await source.key else { return nil }
        return OpenVault(try await source.vault(for: board), key: key)
    }
}

extension Library.Index {
    /// Makes the list agree with the packages, in case the app was killed while a lock changed.
    /// The packages are what counts: each is replaced in one step. Returns the titles of boards that should have been
    /// encrypted and are not.
    mutating func matchLocks(in package: (UUID) -> URL) -> [String] {
        var readable: [String] = []
        for i in boards.indices {
            let url = package(boards[i].id)
            if BoardFiles.isEncrypted(url) {
                (boards[i].locked, boards[i].encrypted, boards[i].tags) = (true, true, nil)
            } else if boards[i].encrypted == true,
                FileManager.default.fileExists(atPath: url.appending(path: BoardFiles.manifest).path)
            {
                // Still locked: whoever was removing the lock has to finish that. If nobody was, the files have
                // been replaced, so encrypting them is offered again.
                (boards[i].encrypted, boards[i].encryptionOffered) = (nil, nil)
                readable.append(boards[i].title)
            }
        }
        return readable
    }
}
