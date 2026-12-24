import Foundation

/// What a sync did, for the person to see.
public struct SyncReport: Equatable, Sendable {
    public var date: Date
    /// Files other devices have put in the folder that have not reached this device yet.
    public var waiting = 0
    /// What was left out, and why. Nothing here has been lost.
    public var problems: [String] = []
    /// Locked boards that this device no longer puts in the folder, but others may still have there.
    public var exposed: Set<UUID> = []
    /// Boards of this device that are in the folder.
    public var sent: Set<UUID> = []
    /// How many boards there are in the folder, from every device, without those in Recently Deleted.
    public var inFolder = 0
}

/// The board on screen has an editor, which has to take in changes itself.
public struct SyncScreen: Sendable {
    public enum Answer: Sendable {
        case notOpen, taken
        /// It is no longer the board that was asked about.
        case changed
    }

    /// Shows `merged` in place of `old`, and returns once it has been saved.
    public var show: @MainActor @Sendable (_ merged: Board, _ old: Board) async -> Answer

    @preconcurrency
    public init(show: @escaping @MainActor @Sendable (_ merged: Board, _ old: Board) async -> Answer) {
        self.show = show
    }

    /// No board is on screen.
    static let blank = Self { _, _ in .notOpen }
}

/// Keeps a library the same as those of a person's other devices, by way of a folder all of them can reach:
///
///     AnyColourSync/
///       devices/<device>/index           what the device has: `SyncIndex`
///       devices/<device>/<hash>.board    a `CollaborationState`, compressed
///       assets/<hash>.bin                pictures and files, as in a board package, and `ShapeContents`
///
/// A device only ever writes in its own folder, so no two write the same file. Files named by their contents
/// are written before the index that names them, so a device that sees some of the files but not others
/// knows to wait. A file being absent never means that anything was deleted.
///
/// The library stays the source of truth. A locked board is not put in the folder, where its lock would not
/// guard it, and one that is encrypted is left alone altogether.
public actor LibrarySync {
    static let devices = "devices"
    static let assets = "assets"
    static let index = "index"

    /// What this device remembers between syncs.
    struct State: Codable {
        var device = UUID()
        var catalog = SyncCatalog()
        @KeyedByID var boards: [UUID: Record] = [:]
        /// Hashes of the last two indexes written.
        var published: [String] = []
        /// Assets that were named by an index of this device and may still be in the folder.
        var shared: Set<String> = []
        /// Since sync was turned on, until the devices in the folder have been heard.
        var isBeginning: Bool?

        /// What was remembered, if there is anything and it makes sense.
        static func read(_ data: Data?) -> Self? {
            guard let saved = data.flatMap({ try? JSONDecoder().decode(Self.self, from: $0) }),
                saved.catalog.isSound, saved.boards.values.allSatisfy(\.seen.isSound)
            else { return nil }
            return saved
        }
    }

    struct Record: Codable, Equatable {
        /// The board file that the replica agrees with.
        var revision: String?
        /// Hash and size of the replica, which is also the file to put in the shared folder.
        var file = ""
        var size = 0
        var assets: [String] = []
        /// Whether other devices would accept it.
        var isSendable = true
        var seen = SyncVector()
        var overruled: Set<CollaborationStamp> = []
        /// The last file taken in from each other device.
        @KeyedByID var merged: [UUID: String] = [:]
        var locked = false
        /// The encrypted board file whose changes have been counted.
        var sealedRevision: String?
    }

    let library: Library
    let directory: URL
    var state: State
    var report = SyncReport(date: .distantPast)
    private var isRunning = false

    /// `directory` is where to remember what has been synced. It has to be on this device.
    public init(library: Library, directory: URL) {
        (self.library, self.directory) = (library, directory)
        // Without it, everything is compared afresh, as on a device that has never synced.
        let saved = try? Data(contentsOf: Self.stateURL(directory))
        DurableFile.deleteLeftovers(in: directory)
        var memory = State.read(saved) ?? State()
        // The app may have been killed between encrypting a board and forgetting what was on it.
        let hidden = memory.catalog.boards.keys.filter { BoardFiles.isEncrypted(library.packageURL(for: $0)) }
        for id in hidden {
            memory.forgetContents(of: id)
            try? FileManager.default.removeItem(at: Self.replicaURL(id, in: directory))
        }
        if !hidden.isEmpty { try? Self.remember(try JSONEncoder().encode(memory), at: Self.stateURL(directory)) }
        state = memory
    }

    /// Exchanges changes with whatever other devices have left in the `chosen` folder. Save open boards first.
    /// Fails without having changed anything if the folder cannot be reached.
    public func sync(with chosen: URL, screen: SyncScreen) async throws -> SyncReport {
        try await alone {
            let folder = try SyncFolder(in: chosen)
            if try await twin(in: folder) != nil {
                (state.device, state.published) = (UUID(), [])
                try saveState()
            }
            let (others, isComplete) = try await indexes(in: folder)
            await captureAll()
            try await reconcile(with: others)
            await mergeBoards(from: others, in: folder, screen: screen)
            await mergeShapes(from: others, in: folder)
            try await publish(to: folder, others: others.map(\.index), isComplete: isComplete)
            return report
        }
    }

    /// Does `work` with a report of its own, one at a time.
    func alone<T: Sendable>(_ work: () async throws -> T) async throws -> T {
        guard !isRunning else { throw SyncError.busy }
        isRunning = true
        defer { isRunning = false }
        report = SyncReport(date: library.now())
        return try await work()
    }

    // MARK: Other devices

    struct Other {
        var device: UUID
        var index: SyncIndex
    }

    /// If somebody else has written this device's index, the library was copied to another device, sync memory
    /// and all. The two have to be told apart, or each would take the other's changes for its own. Returns the index
    /// of the other.
    func twin(in folder: SyncFolder) async throws -> SyncIndex? {
        guard case .data(let data) = try await folder.read(path(Self.index)),
            !state.published.contains(BoardStore.hash(data))
        else { return nil }
        return try? SyncFile.index(in: data)
    }

    /// The other devices' indexes, and whether that is all of them.
    func indexes(in folder: SyncFolder) async throws -> (others: [Other], isComplete: Bool) {
        var others: [Other] = []
        var isComplete = true
        let names = try await folder.list(Self.devices).keys.compactMap(UUID.init(uuidString:))
        for device in names.sorted() where device != state.device {
            switch try await folder.read("\(Self.devices)/\(device.uuidString)/\(Self.index)") {
            case .data(let data):
                do {
                    others.append(Other(device: device, index: try SyncFile.index(in: data)))
                    continue
                } catch { note(unreadable: error) }
            case .waiting: report.waiting += 1
            case .missing: continue
            }
            isComplete = false
        }
        return (others, isComplete)
    }

    /// Brings the list of boards and folders up to date.
    private func reconcile(with others: [Other]) async throws {
        let locks = state.boards.mapValues(\.locked)
        // A library whose list was lost still has its boards. Only one that is really gone was deleted.
        let gone = Set(locks.keys.filter { !isHere($0) })
        let hidden = Set(state.catalog.boards.keys.filter(isEncrypted))
        let (old, device, date) = (state.catalog, state.device, library.now())
        let offered = state.isBeginning == true ? Self.boards(offeredBy: others.map(\.index), knowing: old) : []
        let (catalog, purged) = try await library.updateIndex { index, held in
            var catalog = old
            // Deleted here while sync was off, but not by those who still have it.
            for i in index.boards.indices where offered.contains(index.boards[i].id) {
                index.boards[i].deleted = nil
            }
            let listed = Set(index.boards.map(\.id))
            catalog.record(index, locks: locks, gone: gone.subtracting(listed), by: device)
            let mine = catalog
            for other in others { catalog.join(other.index.catalog) }
            // Other devices may not know yet that these are locked.
            catalog = catalog.hidingDetails(of: hidden)
            catalog.spare(hidden, by: device, at: date)
            return (catalog, catalog.apply(to: &index, after: mine, held: held))
        }
        (state.catalog, state.isBeginning) = (catalog, nil)
        for id in purged { await library.discard(id) }
        for id in gone.union(purged) {
            state.boards[id] = nil
            try? FileManager.default.removeItem(at: replicaURL(id))
        }
        for info in await library.index.boards { state.boards[info.id]?.locked = info.locked ?? false }
        try saveState()
    }

    // MARK: Memory

    func path(_ file: String) -> String { "\(Self.devices)/\(state.device.uuidString)/\(file)" }

    func replicaURL(_ id: UUID) -> URL { Self.replicaURL(id, in: directory) }

    private static func replicaURL(_ id: UUID, in directory: URL) -> URL {
        directory.appending(path: "\(id.uuidString).board")
    }

    static func stateURL(_ directory: URL) -> URL { directory.appending(path: "state.json") }

    func saveState() throws { try Self.remember(try JSONEncoder().encode(state), at: Self.stateURL(directory)) }

    static func remember(_ data: Data, at url: URL) throws {
        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try DurableFile.replace(url, with: data, flush: F_BARRIERFSYNC)
    }

    func note(_ problem: String) {
        if !report.problems.contains(problem) { report.problems.append(problem) }
    }

    /// Skipping a file loses nothing: the device it came from still has what was in it.
    func note(unreadable error: any Error) {
        if case SyncFile.Failure.newerVersion = error {
            note("Another device has a newer version of the app. Update this one to sync with it.")
            return
        }
        note(
            "A file from another device could not be read and was skipped. It is replaced when that device next syncs.")
    }
}
