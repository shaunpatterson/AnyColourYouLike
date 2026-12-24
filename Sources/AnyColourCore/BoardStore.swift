import CryptoKit
import Foundation

public enum BoardStoreError: Error, Equatable {
    case unsupportedVersion(Int)
    case invalidChunkName(String)
    case corruptChunk(String)
    /// An item whose own fields contradict each other.
    case invalidItem(UUID)
    /// A package to import holds a link, or something else that is not a plain file.
    case unsafePackage(String)
}

/// Reads and writes a board package:
///
///     Name.anycolour/
///       manifest.json           board, items back to front; ink items name a chunk
///       objects/<sha256>.json   immutable stroke arrays, named by content hash
///       versions/<uuid>.json    earlier manifests, see `BoardVersion`
///
/// Pictures are `objects/<sha256>.bin`. Chunks are written before the manifest, and every file
/// reaches the disk before it atomically takes its name, so a save that fails, is killed or loses
/// power part-way leaves the previous board readable.
public actor BoardStore {
    public static let formatVersion = 1
    /// Hex digits in a chunk name.
    static let hashLength = SHA256.byteCount << 1

    let manifestURL: URL
    let objectsURL: URL
    let versionsURL: URL
    /// Date of the latest version, once it has been looked up.
    var newestVersionDate: Date?
    /// Unused files may only be deleted before this store writes anything; see `collectGarbage`.
    var mayCollect = true
    /// Ink already on disk, so unchanged items are not re-encoded on every autosave.
    private var saved: [UUID: (strokes: [Stroke], chunk: String)] = [:]

    public init(url: URL) {
        manifestURL = url.appending(path: "manifest.json")
        objectsURL = url.appending(path: "objects", directoryHint: .isDirectory)
        versionsURL = url.appending(path: "versions", directoryHint: .isDirectory)
    }

    public func save(_ board: Board) throws {
        let (manifest, ink) = try store(board)
        try write(manifest)
        saved = ink
    }

    /// Writes the ink of `board` and returns the manifest that would make it current.
    func store(_ board: Board) throws -> (manifest: Manifest, ink: [UUID: (strokes: [Stroke], chunk: String)]) {
        mayCollect = false
        try FileManager.default.createDirectory(at: objectsURL, withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys

        var next: [UUID: (strokes: [Stroke], chunk: String)] = [:]
        var entries: [Manifest.Entry] = []
        entries.reserveCapacity(board.items.count)

        for item in board.items {
            var entry = Manifest.Entry(
                id: item.id, locked: item.locked, group: item.group,
                rotation: item.rotation == 0 ? nil : item.rotation, meta: item.meta == ItemMeta() ? nil : item.meta)
            if case .ink(let strokes) = item.content {
                let chunk = try store(strokes, of: item.id, using: encoder)
                entry.ink = chunk
                next[item.id] = (strokes, chunk)
            } else {
                entry.content = item.content
            }
            entries.append(entry)
        }

        let manifest = Manifest(
            version: Self.formatVersion, id: board.id, title: board.title, items: entries,
            background: board.background, showsGrid: board.showsGrid, scenes: board.scenes,
            layers: board.layers.isEmpty ? nil : board.layers, paper: board.paper)
        return (manifest, next)
    }

    /// Replaces the manifest. The full flush also makes every chunk written before it permanent.
    func write(_ manifest: Manifest) throws {
        mayCollect = false
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        try DurableFile.replace(manifestURL, with: encoder.encode(manifest), flush: F_FULLFSYNC)
    }

    /// Returns the chunk holding `strokes`, writing it unless it is already on disk.
    private func store(_ strokes: [Stroke], of id: UUID, using encoder: JSONEncoder) throws -> String {
        let files = FileManager.default
        if let old = saved[id], old.strokes == strokes, files.fileExists(atPath: chunkURL(old.chunk).path) {
            return old.chunk
        }
        let data = try encoder.encode(strokes)
        let name = Self.hash(data)
        let url = chunkURL(name)
        if !files.fileExists(atPath: url.path) { try DurableFile.replace(url, with: data, flush: F_BARRIERFSYNC) }
        return name
    }

    public func load() throws -> Board { try board(from: readManifest()) }

    func readManifest() throws -> Manifest { try Self.manifest(in: Data(contentsOf: manifestURL)) }

    static func manifest(in data: Data) throws -> Manifest {
        let decoder = JSONDecoder()
        // Check the version first: a newer layout may not decode as `Manifest`.
        try requireSupported(decoder.decode(Version.self, from: data).version)
        try requireBounded(data)
        return try decoder.decode(Manifest.self, from: data)
    }

    /// Sums of enormous numbers are no longer numbers, and a board with one of those in it cannot be saved.
    static func requireBounded(_ data: Data) throws {
        guard CollaborationCheck.numbersAreBounded(data) else {
            throw DecodingError.dataCorrupted(.init(codingPath: [], debugDescription: "A number is out of range"))
        }
    }

    static func requireSupported(_ version: Int) throws {
        guard version == formatVersion else { throw BoardStoreError.unsupportedVersion(version) }
    }

    /// Reads the chunks `manifest` names, checking everything a stranger's file could get wrong.
    func board(from manifest: Manifest) throws -> Board {
        var chunks = readInk(manifest.items.filter { $0.content == nil }.map { $0.ink ?? "" })[...]
        var next: [UUID: (strokes: [Stroke], chunk: String)] = [:]
        let items = try manifest.items.map { entry -> Item in
            if let content = entry.content {
                if case .table(let table) = content { try Self.validate(table, of: entry.id) }
                return Item(
                    id: entry.id, content: content, locked: entry.locked, group: entry.group,
                    rotation: entry.rotation ?? 0, meta: entry.meta ?? ItemMeta())
            }
            let strokes = try chunks.removeFirst().get()
            next[entry.id] = (strokes, entry.ink ?? "")
            return Item(
                id: entry.id, content: .ink(strokes), locked: entry.locked, group: entry.group,
                meta: entry.meta ?? ItemMeta())
        }
        saved = next
        var board = Board(
            id: manifest.id, title: manifest.title, items: items, background: manifest.background,
            showsGrid: manifest.showsGrid, scenes: manifest.scenes, layers: manifest.layers ?? [])
        board.paper = manifest.paper
        return board
    }

    /// Stores picture bytes and returns the name items refer to them by.
    public func addAsset(_ data: Data) throws -> String {
        mayCollect = false
        try FileManager.default.createDirectory(at: objectsURL, withIntermediateDirectories: true)
        let name = Self.hash(data)
        try DurableFile.replace(assetURL(name), with: data, flush: F_FULLFSYNC)
        return name
    }

    public func asset(_ name: String) throws -> Data {
        try Self.validate(name)
        let data = try Data(contentsOf: assetURL(name))
        guard Self.hash(data) == name else { throw BoardStoreError.corruptChunk(name) }
        return data
    }

    static func isObjectName(_ name: some StringProtocol) -> Bool {
        name.utf8.count == hashLength && name.allSatisfy(\.isHexDigit)
    }

    /// Board files can come from anyone: never let a chunk name leave `objects/`.
    static func validate(_ name: String) throws {
        guard isObjectName(name) else { throw BoardStoreError.invalidChunkName(name) }
    }

    /// Drawing indexes `cells` by row and column, so a table that lies about its size would crash.
    private static func validate(_ table: Table, of id: UUID) throws {
        let (count, overflow) = table.rows.multipliedReportingOverflow(by: table.columns)
        guard table.rows > 0, table.columns > 0, !overflow, count == table.cells.count else {
            throw BoardStoreError.invalidItem(id)
        }
    }

    func assetURL(_ name: String) -> URL {
        objectsURL.appending(path: "\(name).bin")
    }

    func chunkURL(_ name: String) -> URL {
        objectsURL.appending(path: "\(name).json")
    }

    static func hash(_ data: Data) -> String {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }

    private struct Version: Decodable { var version: Int }

    struct Manifest: Codable {
        /// Exactly one of `ink` and `content` is set.
        struct Entry: Codable {
            var id: UUID
            var locked: Bool
            var group: UUID?
            var rotation: Double?
            var meta: ItemMeta?
            var ink: String?
            var content: Item.Content?
        }

        var version: Int
        var id: UUID
        var title: String
        var items: [Entry]
        var background: RGBA
        var showsGrid: Bool
        var scenes: [BoardScene]
        var layers: [Layer]?
        var paper: Paper?
    }
}

/// Replaces a file so that a crash or power loss leaves either the old contents or the new.
enum DurableFile {
    /// `F_BARRIERFSYNC` puts the bytes on disk ahead of anything written later, the rename included.
    /// `F_FULLFSYNC` also empties the drive's cache, making everything written so far permanent.
    static func replace(_ url: URL, with data: Data, flush: Int32) throws {
        let temporary = url.deletingLastPathComponent().appending(path: ".\(UUID().uuidString).tmp")
        do {
            // Atomic by the rename below, after a flush that `.atomic` would not do.
            // nosemgrep: acyl-board-writes-are-atomic
            try data.write(to: temporary)
            let handle = try FileHandle(forWritingTo: temporary)
            defer { try? handle.close() }
            // Some volumes refuse the Apple-specific calls; plain fsync is the most they offer.
            if fcntl(handle.fileDescriptor, flush) == -1 { try handle.synchronize() }
            guard rename(temporary.path, url.path) == 0 else {
                throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
            }
        } catch {
            try? FileManager.default.removeItem(at: temporary)
            throw error
        }
    }
}
