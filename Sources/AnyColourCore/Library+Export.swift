import Foundation

/// Where each board goes when the whole library is written to files.
public struct ExportPlan: Sendable {
    public struct Entry: Sendable {
        public var board: BoardInfo
        /// Path of the folder it goes in, within the export; empty for the outermost.
        public var folder: String
        /// The name of its files, without an extension.
        public var name: String
    }

    /// Leaves room within the 1024 bytes a path may have.
    private static let pathLimit = 500

    public private(set) var entries: [Entry] = []
    public private(set) var leftOut: [LeftOutBoard] = []

    init(boards: [BoardInfo], folders: [Folder], endings: [String]) {
        var names: [String: FileNames] = [:]
        var paths: [UUID: String] = [:]
        func path(_ id: UUID?, inside: Set<UUID>) -> String {
            // A damaged list could have folders inside each other.
            guard let id, !inside.contains(id), let folder = folders.first(where: { $0.id == id }) else { return "" }
            if let known = paths[id] { return known }
            let parent = path(folder.parent, inside: inside.union([id]))
            var name = FileName.safe(folder.name, or: "Folder")
            if parent.utf8.count + name.utf8.count > Self.pathLimit {
                paths[id] = parent
                return parent
            }
            name = names[parent, default: FileNames()].claim(name)
            paths[id] = parent.isEmpty ? name : "\(parent)/\(name)"
            return paths[id] ?? parent
        }
        for folder in folders { _ = path(folder.id, inside: []) }
        for board in boards {
            // Files have no lock.
            if board.locked == true {
                leftOut.append(LeftOutBoard(title: board.title, reason: .locked))
                continue
            }
            let folder = path(board.folder, inside: [])
            let name = names[folder, default: FileNames()]
                .claim(FileName.safe(board.title, or: "Untitled"), endings: endings)
            entries.append(Entry(board: board, folder: folder, name: name))
        }
    }
}

public extension Library {
    /// `endings` are those of the files each board is written to.
    func exportPlan(endings: [String]) -> ExportPlan {
        let (boards, folders) = listing()
        return ExportPlan(boards: boards, folders: folders, endings: endings)
    }

    /// Makes a new folder for an export of the whole library.
    nonisolated func makeExportFolder(in chosen: URL) throws -> URL {
        try FileNames.makeFolder("Any Colour You Like Export \(FileNames.stamp(now()))", in: chosen)
    }

    /// Copies a board as last saved, without its history.
    nonisolated func copyPackage(of id: UUID, to url: URL) async throws {
        let files = try await store(for: id).files(in: packageURL(for: id), history: false)
        try await StagedFile.make(url) { try files.copy(to: $0) { _ in } }
    }
}
