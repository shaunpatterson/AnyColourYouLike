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
    @discardableResult
    public func importPackage(at url: URL, folder: UUID?) async throws -> Board {
        try Self.requirePlainFiles(in: url)
        let source = BoardStore(url: url)
        var board = try await source.load()
        board.id = UUID()
        try await add(board, copying: source, folder: folder)
        return board
    }

    /// Where the board's package is, for sharing a copy. It holds the version history too.
    nonisolated public func packageURL(for id: UUID) -> URL {
        root.appending(path: "\(id.uuidString).anycolour")
    }

    /// Rejects links, which could pull in files from outside the package, and anything else unusual.
    private static func requirePlainFiles(in package: URL) throws {
        let files = FileManager.default
        func require(_ type: FileAttributeType, at url: URL) throws {
            // Unlike `fileExists`, this describes a link itself rather than its target.
            guard try files.attributesOfItem(atPath: url.path)[.type] as? FileAttributeType == type else {
                throw BoardStoreError.unsafePackage(url.lastPathComponent)
            }
        }
        try require(.typeDirectory, at: package)
        try require(.typeRegular, at: package.appending(path: "manifest.json"))
        let objects = package.appending(path: "objects")
        guard files.fileExists(atPath: objects.path) else { return }
        try require(.typeDirectory, at: objects)
        for name in try files.contentsOfDirectory(atPath: objects.path) {
            try require(.typeRegular, at: objects.appending(path: name))
        }
    }
}
