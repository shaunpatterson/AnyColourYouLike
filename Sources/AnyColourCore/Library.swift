import Foundation

public struct BoardInfo: Codable, Equatable, Sendable, Identifiable {
    public var id: UUID
    public var title: String
    public var folder: UUID?
    public var favorite: Bool
    public var modified: Date
    /// Set while the board is in Recently Deleted.
    public var deleted: Date?
    /// Needs the device owner, or its password, to open.
    public var locked: Bool?
    /// Its files are encrypted, tags included. Boards locked by earlier versions of the app, or by another
    /// device, are locked without this: only the app's screens guard them.
    public var encrypted: Bool?
    /// Whether encrypting a board that is only locked has been suggested.
    public var encryptionOffered: Bool?
    /// Restored from a backup without being decrypted, so what is inside still says it is the board it was copied
    /// from. That is put right when it is first unlocked.
    public var isUnsettled: Bool?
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
    /// How many versions of a board are kept, apart from those with a name.
    public static let keptVersions = BoardStore.unlabelledVersionLimit

    struct Index: Codable, Equatable {
        var boards: [BoardInfo] = []
        var folders: [Folder] = []
    }

    let root: URL
    /// The person's own shapes.
    nonisolated public let shapes: ShapeShelf
    private let indexURL: URL
    var index: Index
    var stores: [UUID: BoardStore] = [:]
    /// Boards somebody is working on, and how many times over; see `hold`.
    var held: [UUID: Int] = [:]
    var replacing: [UUID: Task<String?, any Error>] = [:]
    /// Boards whose files are being made smaller, with those who wait to open them.
    var reserved: [UUID: [CheckedContinuation<Void, Never>]] = [:]
    let now: @Sendable () -> Date
    /// Encrypted boards deleted for good just now, whose keys nobody needs any more.
    nonisolated public let purgedEncrypted: [UUID]
    /// Titles of boards that were encrypted when this library was last used, and now are not: removing the lock was
    /// interrupted, or somebody has replaced the files.
    nonisolated public let foundReadable: [String]
    /// Whether there were any boards, deleted ones included, when the app started.
    nonisolated public let hadBoards: Bool
    /// Told how far encrypting or decrypting a board has come. For tests.
    var watcher: BoardStore.Watcher = { _ in }
    /// The same for those outside this module, who need not know which step it is.
    package func onStep(_ body: @escaping @Sendable () -> Void) { watcher = { _ in body() } }

    @preconcurrency
    public init(root: URL, now: @escaping @Sendable () -> Date = { Date() }) throws {
        (self.root, self.now, shapes) = (root, now, ShapeShelf(in: root))
        let list = root.appending(path: "library.json")
        indexURL = list
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        var saved = Index()
        if FileManager.default.fileExists(atPath: list.path) {
            saved = try JSONDecoder().decode(Index.self, from: Data(contentsOf: list))
        }
        // Purge what has been in Recently Deleted past the retention period.
        let cutoff = now().addingTimeInterval(-Self.retention)
        var purged: [UUID] = []
        for info in saved.boards where info.deleted.map({ $0 < cutoff }) ?? false {
            if info.encrypted == true { purged.append(info.id) }
            try? FileManager.default.removeItem(at: root.appending(path: "\(info.id.uuidString).anycolour"))
        }
        purgedEncrypted = purged
        saved.boards.removeAll { $0.deleted.map { $0 < cutoff } ?? false }
        DurableFile.deleteLeftovers(in: root)
        let before = saved
        foundReadable = saved.matchLocks { root.appending(path: "\($0.uuidString).anycolour") }
        if saved != before { try? Self.write(saved, to: list) }
        index = saved
        hadBoards = !saved.boards.isEmpty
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
        try await add(board, folder: folder, locked: nil)
        return board
    }

    private func add(_ board: Board, folder: UUID?, locked: Bool?) async throws {
        let store = store(for: board.id)
        try await store.save(board)
        var info = BoardInfo(id: board.id, title: board.title, folder: folder, favorite: false, modified: now())
        if await store.key != nil { (info.locked, info.encrypted) = (true, true) } else { info.locked = locked }
        index.boards.append(info)
        try writeIndex()
    }

    /// The copy of a locked board is locked too, and has the same password if it has one.
    @discardableResult
    public func duplicate(_ id: UUID) async throws -> Board {
        let source = store(for: id)
        var board = try await source.load()
        board.id = UUID()
        board.title += " copy"
        let vault = try await sharedVault(of: source, for: board.id)
        let info = index.boards.first { $0.id == id }
        try await add(board, copying: source, folder: info?.folder, vault: vault, locked: info?.locked)
        return board
    }

    /// Adds `board` as a new package, bringing its files from `source`. Leaves nothing behind on failure.
    func add(
        _ board: Board, copying source: BoardStore, folder: UUID?, vault: OpenVault?, locked: Bool?
    ) async throws {
        do {
            let target = store(for: board.id)
            if let vault { try await target.begin(vault.vault, key: vault.key) }
            for asset in Set(board.assets) {
                _ = try await target.addAsset(try await source.asset(asset))
            }
            try await add(board, folder: folder, locked: locked)
        } catch {
            index.boards.removeAll { $0.id == board.id }
            stores[board.id] = nil
            try? FileManager.default.removeItem(at: packageURL(for: board.id))
            throw error
        }
    }

    func edit(_ id: UUID, _ body: (inout BoardInfo) -> Void) throws {
        guard let i = index.boards.firstIndex(where: { $0.id == id }) else { return }
        body(&index.boards[i])
        try writeIndex()
    }

    public func rename(_ id: UUID, to title: String) async throws {
        await hold(id)
        do {
            var board = try await open(id)
            board.title = title
            try await save(board)
        } catch {
            await release(id)
            throw error
        }
        await release(id)
    }

    public func setFavorite(_ id: UUID, _ favorite: Bool) throws { try edit(id) { $0.favorite = favorite } }
    public func move(_ id: UUID, to folder: UUID?) throws { try edit(id) { $0.folder = folder } }
    public func delete(_ id: UUID) throws { try edit(id) { $0.deleted = now() } }
    public func restore(_ id: UUID) throws { try edit(id) { $0.deleted = nil } }
    public func setLocked(_ id: UUID, _ locked: Bool) throws { try edit(id) { $0.locked = locked ? true : nil } }

    /// Tags are words without spaces or `#`, kept once each regardless of case.
    public func setTags(_ id: UUID, _ tags: [String]) throws {
        // The list of boards can be read by anyone who can read the disk.
        guard info(id)?.encrypted != true else { throw VaultError.locked }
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

    func writeIndex() throws { try Self.write(index, to: indexURL) }

    private static func write(_ index: Index, to url: URL) throws {
        try DurableFile.replace(url, with: JSONEncoder().encode(index), flush: F_BARRIERFSYNC)
    }
}
