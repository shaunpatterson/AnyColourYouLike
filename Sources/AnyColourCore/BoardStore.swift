import CryptoKit
import Foundation

public enum BoardStoreError: Error, Equatable {
    case unsupportedVersion(Int)
    case invalidChunkName(String)
    case corruptChunk(String)
}

/// Reads and writes a board package:
///
///     Name.anycolour/
///       manifest.json        board, items back to front; ink items name a chunk
///       objects/<sha256>.json   immutable stroke arrays, named by content hash
///
/// Pictures are `objects/<sha256>.bin`. Chunks are written before the manifest, and the
/// manifest is replaced atomically, so a save that fails or is killed part-way leaves the
/// previous board readable.
/// Not yet covered: power loss (no fsync) and removal of unreferenced chunks.
public actor BoardStore {
    public static let formatVersion = 1
    /// Hex digits in a chunk name.
    private static let hashLength = SHA256.byteCount << 1

    private let manifestURL: URL
    private let objectsURL: URL
    /// Ink already on disk, so unchanged items are not re-encoded on every autosave.
    private var saved: [UUID: (strokes: [Stroke], chunk: String)] = [:]

    public init(url: URL) {
        manifestURL = url.appending(path: "manifest.json")
        objectsURL = url.appending(path: "objects", directoryHint: .isDirectory)
    }

    public func save(_ board: Board) throws {
        let files = FileManager.default
        try files.createDirectory(at: objectsURL, withIntermediateDirectories: true)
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
                if let old = saved[item.id], old.strokes == strokes,
                    files.fileExists(atPath: chunkURL(old.chunk).path)
                {
                    entry.ink = old.chunk
                } else {
                    let data = try encoder.encode(strokes)
                    let name = Self.hash(data)
                    let url = chunkURL(name)
                    if !files.fileExists(atPath: url.path) { try data.write(to: url, options: .atomic) }
                    entry.ink = name
                }
                next[item.id] = entry.ink.map { (strokes, $0) }
            } else {
                entry.content = item.content
            }
            entries.append(entry)
        }

        let manifest = Manifest(
            version: Self.formatVersion, id: board.id, title: board.title, items: entries,
            background: board.background, showsGrid: board.showsGrid, scenes: board.scenes,
            layers: board.layers.isEmpty ? nil : board.layers)
        try encoder.encode(manifest).write(to: manifestURL, options: .atomic)
        saved = next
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
        if !files.fileExists(atPath: url.path) { try data.write(to: url, options: .atomic) }
        return name
    }

    public func load() throws -> Board {
        let decoder = JSONDecoder()
        let data = try Data(contentsOf: manifestURL)
        // Check the version first: a newer layout may not decode as `Manifest`.
        let version = try decoder.decode(Version.self, from: data).version
        guard version == Self.formatVersion else { throw BoardStoreError.unsupportedVersion(version) }
        let manifest = try decoder.decode(Manifest.self, from: data)

        var next: [UUID: (strokes: [Stroke], chunk: String)] = [:]
        let items = try manifest.items.map { entry -> Item in
            if let content = entry.content {
                return Item(
                    id: entry.id, content: content, locked: entry.locked, group: entry.group,
                    rotation: entry.rotation ?? 0, meta: entry.meta ?? ItemMeta())
            }
            let name = entry.ink ?? ""
            try Self.validate(name)
            let chunk = try Data(contentsOf: chunkURL(name))
            guard Self.hash(chunk) == name else { throw BoardStoreError.corruptChunk(name) }
            let strokes = try decoder.decode([Stroke].self, from: chunk)
            next[entry.id] = (strokes, name)
            return Item(
                id: entry.id, content: .ink(strokes), locked: entry.locked, group: entry.group,
                meta: entry.meta ?? ItemMeta())
        }
        saved = next
        return Board(
            id: manifest.id, title: manifest.title, items: items, background: manifest.background,
            showsGrid: manifest.showsGrid, scenes: manifest.scenes, layers: manifest.layers ?? [])
    }

    /// Stores picture bytes and returns the name items refer to them by.
    public func addAsset(_ data: Data) throws -> String {
        try FileManager.default.createDirectory(at: objectsURL, withIntermediateDirectories: true)
        let name = Self.hash(data)
        try data.write(to: assetURL(name), options: .atomic)
        return name
    }

    public func asset(_ name: String) throws -> Data {
        try Self.validate(name)
        let data = try Data(contentsOf: assetURL(name))
        guard Self.hash(data) == name else { throw BoardStoreError.corruptChunk(name) }
        return data
    }

    /// Board files can come from anyone: never let a chunk name leave `objects/`.
    private static func validate(_ name: String) throws {
        guard name.utf8.count == hashLength, name.allSatisfy(\.isHexDigit) else {
            throw BoardStoreError.invalidChunkName(name)
        }
    }

    private func assetURL(_ name: String) -> URL {
        objectsURL.appending(path: "\(name).bin")
    }

    private func chunkURL(_ name: String) -> URL {
        objectsURL.appending(path: "\(name).json")
    }

    private static func hash(_ data: Data) -> String {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }

    private struct Version: Decodable { var version: Int }

    private struct Manifest: Codable {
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
    }
}
