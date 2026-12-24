import AnyColourCore
import CryptoKit
import Foundation

extension Data {
    /// The bytes as text, whatever they are.
    var text: String { String(bytes: self, encoding: .utf8) ?? String(bytes: self, encoding: .isoLatin1) ?? "" }

    /// Writes a scratch file. Not atomically: nobody else reads it, and the system can take longer over a rename than
    /// all the rest of a case takes.
    func put(at url: URL) throws {
        // nosemgrep: acyl-board-writes-are-atomic
        try write(to: url)
    }
}

/// A board written out as the files of a package, by hand, so that each can be damaged on the way.
struct PackageFiles {
    var manifest: Data
    /// Ink, by the name the manifest calls it.
    var chunks: [String: Data]
    var assets: [String: Data]

    init(_ board: Board, assets: [String: Data]) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        var ink: [String: Data] = [:]
        let entries = try board.items.map { item -> Manifest.Entry in
            var entry = Manifest.Entry(
                id: item.id, locked: item.locked, group: item.group, rotation: item.rotation, meta: item.meta)
            if case .ink(let strokes) = item.content {
                let data = try encoder.encode(strokes)
                entry.ink = Self.name(of: data)
                ink[Self.name(of: data)] = data
            } else {
                entry.content = item.content
            }
            return entry
        }
        manifest = try encoder.encode(
            Manifest(
                id: board.id, title: board.title, items: entries, background: board.background,
                showsGrid: board.showsGrid, scenes: board.scenes, layers: board.layers, paper: board.paper,
                appearance: board.appearance, scale: board.scale))
        (chunks, self.assets) = (ink, assets)
    }

    static func name(of data: Data) -> String {
        SHA256.hash(data: data).map { byte in
            let text = String(byte, radix: 16)
            return text.count == 1 ? "0" + text : text
        }.joined()
    }

    /// Changes one chunk and has the manifest call it by its new name, or it would never be read.
    mutating func replaceChunk(_ name: String, with data: Data) {
        chunks[name] = nil
        chunks[Self.name(of: data)] = data
        manifest = Data(
            manifest.text.replacing(name, with: Self.name(of: data)).utf8)
    }

    /// The board the files hold, going by nothing but the types it is made of.
    func board() throws -> Board {
        let decoder = JSONDecoder()
        let read = try decoder.decode(Manifest.self, from: manifest)
        let items = try read.items.map { entry in
            Item(
                id: entry.id,
                content: try entry.content
                    ?? .ink(decoder.decode([Stroke].self, from: chunks[entry.ink ?? ""] ?? Data())),
                locked: entry.locked, group: entry.group, rotation: entry.rotation, meta: entry.meta)
        }
        var board = Board(
            id: read.id, title: read.title, items: items, background: read.background, showsGrid: read.showsGrid,
            scenes: read.scenes, layers: read.layers)
        (board.paper, board.appearance, board.scale) = (read.paper, read.appearance, read.scale)
        return board
    }

    func put(in folder: URL) throws {
        let objects = folder.appending(path: "objects")
        try FileManager.default.createDirectory(at: objects, withIntermediateDirectories: true)
        try manifest.put(at: folder.appending(path: "manifest.json"))
        for (name, data) in chunks { try data.put(at: objects.appending(path: "\(name).json")) }
        for (name, data) in assets { try data.put(at: objects.appending(path: "\(name).bin")) }
    }

    private struct Manifest: Codable {
        struct Entry: Codable {
            var id: UUID
            var locked: Bool
            var group: UUID?
            var rotation: Double
            var meta: ItemMeta
            var ink: String?
            var content: Item.Content?
        }

        var version = 1
        var id: UUID
        var title: String
        var items: [Entry]
        var background: RGBA
        var showsGrid: Bool
        var scenes: [BoardScene]
        var layers: [Layer]
        var paper: Paper?
        var appearance: BoardAppearance?
        var scale: BoardScale?
    }
}

extension Choices {
    /// The files of a sample board with something wrong in them.
    func damagedPackage(_ board: Board, assets: [String: Data]) throws -> PackageFiles {
        if once(in: 40) { return try PackageFiles(inflated(board), assets: assets) }
        var files = try PackageFiles(board, assets: assets)
        let ink = files.chunks.keys.sorted()
        if !ink.isEmpty, below(2) == 1 {
            let name = pick(ink)
            if let data = files.chunks[name] { files.replaceChunk(name, with: try damagedFile(data)) }
        }
        if ink.isEmpty || below(3) > 0 { files.manifest = try damagedFile(files.manifest) }
        return files
    }

    /// Mostly wrong values, sometimes wrong bytes.
    func damagedFile(_ data: Data) throws -> Data { once(in: 8) ? damagedBytes(data) : try damaged(data) }
}
