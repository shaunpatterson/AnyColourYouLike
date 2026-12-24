import Foundation

/// How much room the library takes, going by the sizes of its files. None of them is opened.
public struct LibraryStorage: Equatable, Sendable {
    /// Bytes in the package of each board.
    public private(set) var boards: [UUID: Int] = [:]
    /// Bytes in everything else: My Shapes, settings, and what sync remembers.
    public private(set) var rest = 0

    public var total: Int { boards.values.reduce(rest, +) }

    init(of root: URL) {
        let keys: Set<URLResourceKey> = [.fileSizeKey, .isRegularFileKey]
        let files = FileManager.default.enumerator(at: root, includingPropertiesForKeys: Array(keys))
        var board: UUID?
        while let url = files?.nextObject() as? URL {
            if files?.level == 1 {
                let isBoard = url.pathExtension == "anycolour"
                board = isBoard ? UUID(uuidString: url.deletingPathExtension().lastPathComponent) : nil
            }
            guard let file = try? url.resourceValues(forKeys: keys), file.isRegularFile == true,
                let size = file.fileSize
            else { continue }
            if let board { boards[board, default: 0] += size } else { rest += size }
        }
    }
}

public extension Library {
    /// What everything here takes.
    @concurrent
    nonisolated func storage() async -> LibraryStorage { LibraryStorage(of: root) }

    /// How much more fits on the disk; `nil` when the system does not say.
    nonisolated var freeSpace: Int? {
        let values = try? root.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey])
        return values?.volumeAvailableCapacityForImportantUsage.map(Int.init)
    }

    /// What the files of a board are for. Reads the list of what is on it, but none of the files. `kind` tells what a
    /// file attached to the board is by its name.
    func storage(of id: UUID, kind: @Sendable (String) -> StoragePart) async throws -> BoardStorage {
        try await store(for: id).storage(kind: kind)
    }

    /// The same, along with what its earlier versions need.
    func survey(of id: UUID, kind: @Sendable (String) -> StoragePart) async throws -> StorageSurvey {
        try await store(for: id).survey(kind: kind)
    }
}
