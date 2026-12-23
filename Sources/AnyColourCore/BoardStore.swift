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
/// Chunks are written before the manifest, and the manifest is replaced atomically, so a save
/// that fails or is killed part-way leaves the previous board readable.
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
            var entry = Manifest.Entry(id: item.id)
            switch item.content {
            case .shape(let shape): entry.shape = shape
            case .sticky(let sticky): entry.sticky = sticky
            case .ink(let strokes):
                let chunk = try store(strokes, of: item.id, using: encoder)
                entry.ink = chunk
                next[item.id] = (strokes, chunk)
            }
            entries.append(entry)
        }

        let manifest = Manifest(version: Self.formatVersion, id: board.id, title: board.title, items: entries)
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
            if let shape = entry.shape { return Item(id: entry.id, content: .shape(shape)) }
            if let sticky = entry.sticky { return Item(id: entry.id, content: .sticky(sticky)) }
            let name = entry.ink ?? ""
            // Board files can come from anyone: never let a chunk name leave `objects/`.
            guard name.utf8.count == Self.hashLength, name.allSatisfy(\.isHexDigit) else {
                throw BoardStoreError.invalidChunkName(name)
            }
            let chunk = try Data(contentsOf: chunkURL(name))
            guard Self.hash(chunk) == name else { throw BoardStoreError.corruptChunk(name) }
            let strokes = try decoder.decode([Stroke].self, from: chunk)
            next[entry.id] = (strokes, name)
            return Item(id: entry.id, content: .ink(strokes))
        }
        saved = next
        return Board(id: manifest.id, title: manifest.title, items: items)
    }

    private func chunkURL(_ name: String) -> URL {
        objectsURL.appending(path: "\(name).json")
    }

    private static func hash(_ data: Data) -> String {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }

    private struct Version: Decodable { var version: Int }

    private struct Manifest: Codable {
        /// Exactly one of `ink`, `shape`, `sticky` is set.
        struct Entry: Codable {
            var id: UUID
            var ink: String?
            var shape: Shape?
            var sticky: Sticky?
        }

        var version: Int
        var id: UUID
        var title: String
        var items: [Entry]
    }
}
