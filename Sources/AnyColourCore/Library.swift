import Foundation

public struct BoardInfo: Codable, Equatable, Sendable, Identifiable {
    public var id: UUID
    public var title: String
    public var folder: UUID?
    public var favorite: Bool
    public var modified: Date
    /// Set while the board is in Recently Deleted.
    public var deleted: Date?
    /// Needs the device owner to open. This guards the app's screens; it does not encrypt the files.
    public var locked: Bool?
    public var tags: [String]?
}

public struct Folder: Codable, Equatable, Sendable, Identifiable {
    public var id: UUID
    public var name: String
    public var parent: UUID?
}

public enum BoardSort: String, CaseIterable, Sendable { case modified, title }

/// The set of boards on this device: one package per board, plus `library.json`.
public actor Library {
    public static let retention: TimeInterval = 30 * 24 * 60 * 60

    struct Index: Codable, Equatable {
        var boards: [BoardInfo] = []
        var folders: [Folder] = []
    }

    let root: URL
    private let indexURL: URL
    var index: Index
    var stores: [UUID: BoardStore] = [:]
    /// Boards somebody is working on, and how many times over; see `hold`.
    var held: [UUID: Int] = [:]
    var replacing: [UUID: Task<String?, any Error>] = [:]
    let now: @Sendable () -> Date

    @preconcurrency
    public init(root: URL, now: @escaping @Sendable () -> Date = { Date() }) throws {
        (self.root, self.now) = (root, now)
        indexURL = root.appending(path: "library.json")
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        if FileManager.default.fileExists(atPath: indexURL.path) {
            index = try JSONDecoder().decode(Index.self, from: Data(contentsOf: indexURL))
        } else {
            index = Index()
        }
        // Purge what has been in Recently Deleted past the retention period.
        let cutoff = now().addingTimeInterval(-Self.retention)
        for info in index.boards where info.deleted.map({ $0 < cutoff }) ?? false {
            try? FileManager.default.removeItem(at: root.appending(path: "\(info.id.uuidString).anycolour"))
        }
        index.boards.removeAll { $0.deleted.map { $0 < cutoff } ?? false }
    }

    public var folders: [Folder] { index.folders }

    /// Live boards, or those in Recently Deleted.
    public func boards(deleted: Bool = false, sortedBy sort: BoardSort = .modified) -> [BoardInfo] {
        index.boards.filter { ($0.deleted != nil) == deleted }.sorted {
            switch sort {
            case .modified: $0.modified > $1.modified
            case .title: $0.title.localizedStandardCompare($1.title) == .orderedAscending
            }
        }
    }

    public func store(for id: UUID) -> BoardStore {
        if let store = stores[id] { return store }
        let store = BoardStore(url: packageURL(for: id))
        stores[id] = store
        return store
    }

    /// The first opening of a board also deletes files that it and its versions no longer use.
    public func open(_ id: UUID) async throws -> Board {
        let store = store(for: id)
        let board = try await store.load()
        // Tidying is optional: the board opens whether or not it succeeds.
        try? await store.collectGarbage()
        return board
    }

    /// Saves, first keeping the board being replaced as a version if the newest is over five minutes old.
    public func save(_ board: Board) async throws {
        let store = store(for: board.id)
        try await store.snapshotIfStale(at: now())
        try await store.save(board)
        try record(board)
    }

    /// Notes in the index that `board` has just changed.
    func record(_ board: Board) throws {
        try edit(board.id) {
            $0.title = board.title
            $0.modified = now()
        }
    }

    @discardableResult
    public func create(title: String, folder: UUID? = nil) async throws -> Board {
        let board = Board(title: title)
        try await add(board, folder: folder)
        return board
    }

    private func add(_ board: Board, folder: UUID?) async throws {
        try await store(for: board.id).save(board)
        index.boards.append(
            BoardInfo(id: board.id, title: board.title, folder: folder, favorite: false, modified: now()))
        try writeIndex()
    }

    @discardableResult
    public func duplicate(_ id: UUID) async throws -> Board {
        let source = store(for: id)
        var board = try await source.load()
        board.id = UUID()
        board.title += " copy"
        try await add(board, copying: source, folder: index.boards.first { $0.id == id }?.folder)
        return board
    }

    /// Adds `board` as a new package, bringing its files from `source`. Leaves nothing behind on failure.
    func add(_ board: Board, copying source: BoardStore, folder: UUID?) async throws {
        do {
            let target = store(for: board.id)
            for asset in Set(board.assets) {
                _ = try await target.addAsset(try await source.asset(asset))
            }
            try await add(board, folder: folder)
        } catch {
            index.boards.removeAll { $0.id == board.id }
            stores[board.id] = nil
            try? FileManager.default.removeItem(at: packageURL(for: board.id))
            throw error
        }
    }

    private func edit(_ id: UUID, _ body: (inout BoardInfo) -> Void) throws {
        guard let i = index.boards.firstIndex(where: { $0.id == id }) else { return }
        body(&index.boards[i])
        try writeIndex()
    }

    public func rename(_ id: UUID, to title: String) async throws {
        await hold(id)
        defer { release(id) }
        var board = try await open(id)
        board.title = title
        try await save(board)
    }

    public func setFavorite(_ id: UUID, _ favorite: Bool) throws { try edit(id) { $0.favorite = favorite } }
    public func move(_ id: UUID, to folder: UUID?) throws { try edit(id) { $0.folder = folder } }
    public func delete(_ id: UUID) throws { try edit(id) { $0.deleted = now() } }
    public func restore(_ id: UUID) throws { try edit(id) { $0.deleted = nil } }
    public func setLocked(_ id: UUID, _ locked: Bool) throws { try edit(id) { $0.locked = locked ? true : nil } }

    /// Tags are words without spaces or `#`, kept once each regardless of case.
    public func setTags(_ id: UUID, _ tags: [String]) throws {
        var seen: Set<String> = []
        let clean = tags.flatMap { $0.split { $0.isWhitespace || $0 == "," || $0 == "#" } }
            .map { String($0.prefix(40)) }
            .filter { seen.insert($0.lowercased()).inserted }
        try edit(id) { $0.tags = clean.isEmpty ? nil : clean }
    }

    public func emptyRecentlyDeleted() throws {
        for info in boards(deleted: true) { try deletePermanently(info.id) }
    }

    public func deletePermanently(_ id: UUID) throws {
        index.boards.removeAll { $0.id == id }
        stores[id] = nil
        try writeIndex()
        try FileManager.default.removeItem(at: packageURL(for: id))
    }

    @discardableResult
    public func createFolder(name: String, parent: UUID? = nil) throws -> Folder {
        let folder = Folder(id: UUID(), name: name, parent: parent)
        index.folders.append(folder)
        try writeIndex()
        return folder
    }

    public func renameFolder(_ id: UUID, to name: String) throws {
        guard let i = index.folders.firstIndex(where: { $0.id == id }) else { return }
        index.folders[i].name = name
        try writeIndex()
    }

    /// Boards and subfolders move up to the removed folder's parent.
    public func deleteFolder(_ id: UUID) throws {
        guard let folder = index.folders.first(where: { $0.id == id }) else { return }
        index.folders.removeAll { $0.id == id }
        for i in index.folders.indices where index.folders[i].parent == id { index.folders[i].parent = folder.parent }
        for i in index.boards.indices where index.boards[i].folder == id { index.boards[i].folder = folder.parent }
        try writeIndex()
    }

    /// Live boards whose title or any item text contains `query`.
    public func search(_ query: String) async -> [BoardInfo] {
        var found: [BoardInfo] = []
        for info in boards() {
            let tagged = (info.tags ?? []).contains { "#\($0)".localizedCaseInsensitiveContains(query) }
            if tagged || info.title.localizedCaseInsensitiveContains(query) {
                found.append(info)
            } else if info.locked != true, let board = try? await open(info.id),
                board.items.contains(where: { $0.text.localizedCaseInsensitiveContains(query) })
            {
                found.append(info)
            }
        }
        return found
    }

    func writeIndex() throws {
        try DurableFile.replace(indexURL, with: JSONEncoder().encode(index), flush: F_BARRIERFSYNC)
    }
}
