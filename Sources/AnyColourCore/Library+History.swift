import Foundation

/// Version history, and sharing boards as packages.
extension Library {
    /// Newest first.
    public func versions(of board: UUID) async throws -> [BoardVersion] {
        try await store(for: board).versions()
    }

    /// Keeps the board as last saved. A labelled version is never pruned.
    public func snapshot(_ board: UUID, label: String?) async throws {
        try await store(for: board).snapshot(label: label, date: now())
    }

    /// Makes an earlier version current and returns it. The state being replaced becomes a version too.
    /// Save any pending edits first, and replace the open board with the result.
    @discardableResult
    public func restore(version: UUID, of board: UUID) async throws -> Board {
        let restored = try await store(for: board).restore(version, date: now())
        try record(restored)
        return restored
    }

    /// Copies a `.anycolour` package from elsewhere into the library as a new board, without its history.
    /// For a URL from a document picker, the caller holds the security scope while this runs.
    ///
    /// An encrypted package needs its password. It stays encrypted, with a key of its own, and unlocked until it
    /// has been held and released.
    @discardableResult
    public func importPackage(at url: URL, folder: UUID?, password: String? = nil) async throws -> Board {
        try Self.requirePlainFiles(in: url)
        let source = BoardStore(url: url)
        if let password { _ = try await source.unlock(password: password) }
        var board = try await source.load()
        board.id = UUID()
        let vault = try password.map { try OpenVault(BoardKey(), password: $0, board: board.id) }
        try await add(board, copying: source, folder: folder, vault: vault, locked: nil)
        return board
    }

    nonisolated public static func isEncrypted(_ package: URL) -> Bool { BoardFiles.isEncrypted(package) }

    /// Puts a copy of the board as last saved in `folder`, without its history.
    public func copy(_ board: UUID, to package: URL) async throws { try await store(for: board).copy(to: package) }

    /// Where the board's package is. It holds the version history too.
    nonisolated public func packageURL(for id: UUID) -> URL {
        root.appending(path: "\(id.uuidString).anycolour")
    }

    /// The most an imported package may have in one file of ink or notes, and in one picture, video or sealed file.
    private static let (noteLimit, objectLimit) = (256 << 20, 1 << 30)

    /// Rejects links, which could pull in files from outside the package, and anything else unusual.
    private static func requirePlainFiles(in package: URL) throws {
        let files = FileManager.default
        func require(_ type: FileAttributeType, at url: URL) throws {
            // Unlike `fileExists`, this describes a link itself rather than its target.
            let found = try files.attributesOfItem(atPath: url.path)
            // Files are read whole, and one that does not fit in memory would end the app.
            let limit = url.lastPathComponent.contains(".json") ? noteLimit : objectLimit
            guard found[.type] as? FileAttributeType == type, (found[.size] as? Int ?? 0) <= limit else {
                throw BoardStoreError.unsafePackage(url.lastPathComponent)
            }
        }
        try require(.typeDirectory, at: package)
        let encrypted = [BoardFiles.vault, BoardFiles.manifest + BoardSeal.suffix]
        for name in isEncrypted(package) ? encrypted : [BoardFiles.manifest] {
            try require(.typeRegular, at: package.appending(path: name))
        }
        let objects = package.appending(path: "objects")
        guard files.fileExists(atPath: objects.path) else { return }
        try require(.typeDirectory, at: objects)
        for name in try files.contentsOfDirectory(atPath: objects.path) {
            try require(.typeRegular, at: objects.appending(path: name))
        }
    }
}
