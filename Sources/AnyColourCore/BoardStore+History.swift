import Foundation

/// A saved earlier state of a board.
public struct BoardVersion: Identifiable, Sendable, Codable, Equatable {
    public var id: UUID
    public var date: Date
    /// `nil` for unlabelled versions, the only ones ever pruned.
    public var label: String?
    public var itemCount: Int

    public init(id: UUID = UUID(), date: Date, label: String? = nil, itemCount: Int) {
        (self.id, self.date, self.label, self.itemCount) = (id, date, label, itemCount)
    }
}

/// Version history, kept as `versions/<id>.json` inside the package, and the clean-up that respects it.
extension BoardStore {
    static let snapshotInterval: TimeInterval = 5 * 60
    static let unlabelledVersionLimit = 50

    private struct Snapshot: Codable {
        var info: BoardVersion
        var manifest: Manifest
    }

    /// The part of a `Snapshot` needed to list it.
    struct Header: Decodable { var info: BoardVersion }

    /// Newest first. A damaged version file is left out rather than hiding the others.
    func versions() throws -> [BoardVersion] {
        let decoder = JSONDecoder()
        return try versionPaths()
            .compactMap { try? decoder.decode(Header.self, from: files.read($0)).info }
            .sorted { $0.date > $1.date }
    }

    /// Keeps the board as it is on disk.
    func snapshot(label: String?, date: Date) throws {
        try keep(readManifest(), label: label, date: date)
    }

    /// Keeps a board that never was current here, such as another device's side of a conflict.
    func keep(_ board: Board, label: String, date: Date) throws {
        try keep(store(board).manifest, label: label, date: date)
    }

    /// Keeps the board on disk if the newest version is older than `snapshotInterval`.
    func snapshotIfStale(at date: Date) throws {
        let newest = try newestVersionDate ?? versions().first?.date ?? .distantPast
        newestVersionDate = newest
        guard date.timeIntervalSince(newest) > Self.snapshotInterval, let manifest = try currentManifest() else {
            return
        }
        try keep(manifest, label: nil, date: date)
    }

    /// Makes a version the current board, after keeping the current one so that this can be reversed.
    func restore(_ id: UUID, date: Date) throws -> Board {
        let manifest = try manifest(ofVersionAt: Self.versionPath(id))
        // Prove the version is whole before anything changes.
        let board = try board(from: manifest)
        if let current = try currentManifest() { try keep(current, label: nil, date: date) }
        try write(manifest)
        return board
    }

    /// Makes a copied board one of its own, along with its versions. `copies` says which boards were copied together
    /// with it, for the cards that lead to them.
    func readdress(to id: UUID, among copies: [UUID: UUID]) throws {
        func change(_ manifest: Manifest) -> Manifest {
            var manifest = manifest
            manifest.id = id
            for i in manifest.items.indices {
                guard case .board(var card) = manifest.items[i].content, let copy = copies[card.board] else { continue }
                card.board = copy
                manifest.items[i].content = .board(card)
            }
            return manifest
        }
        for path in try versionPaths() {
            // One that cannot be read is left out of the board's history anyway.
            guard var kept = try? JSONDecoder().decode(Snapshot.self, from: files.read(path)) else { continue }
            kept.manifest = change(kept.manifest)
            try files.write(JSONEncoder().encode(kept), to: path, flush: F_BARRIERFSYNC)
        }
        // Last, as it is what says whether the board has been here before.
        try write(change(readManifest()))
    }

    /// Deletes chunks and pictures that neither the board nor any of its versions uses.
    ///
    /// Does nothing once this store has written anything: the app adds a picture before saving the item
    /// that shows it, and undo can bring an item back. So it runs at most once, as the board is opened.
    func collectGarbage() throws {
        guard mayCollect else { return }
        mayCollect = false
        try deleteUnused()
    }

    /// The same at any time, for a board that nobody has open.
    func deleteUnused() throws {
        var unused = Set(try files.list(BoardFiles.objects).filter(Self.isCollectable))
        func keep(_ manifest: Manifest) throws {
            unused.subtract(try Self.objects(usedBy: manifest).map(files.location))
        }
        try keep(readManifest())
        guard !unused.isEmpty else { return }
        // A version that cannot be read throws here, and then nothing is deleted.
        for path in try versionPaths() { try keep(manifest(ofVersionAt: path)) }
        for location in unused {
            try FileManager.default.removeItem(at: files.package.appending(path: location))
        }
    }

    /// The manifest on disk, or `nil` when there is nothing worth keeping: none yet, or a damaged one.
    private func currentManifest() throws -> Manifest? {
        guard try files.exists(BoardFiles.manifest) else { return nil }
        do {
            return try readManifest()
        } catch is DecodingError {
            return nil
        }
    }

    private func keep(_ manifest: Manifest, label: String?, date: Date) throws {
        let info = BoardVersion(date: date, label: label, itemCount: manifest.items.count)
        try files.makeFolders()
        let data = try JSONEncoder().encode(Snapshot(info: info, manifest: manifest))
        try files.write(data, to: Self.versionPath(info.id), flush: F_BARRIERFSYNC)
        newestVersionDate = date
        for old in try versions().filter({ $0.label == nil }).dropFirst(Self.unlabelledVersionLimit) {
            try files.remove(Self.versionPath(old.id))
        }
    }

    func manifest(ofVersionAt path: String) throws -> Manifest {
        let data = try files.read(path)
        let manifest = try JSONDecoder().decode(Snapshot.self, from: data).manifest
        try Self.requireSupported(manifest.version)
        try Self.requireBounded(data)
        return manifest
    }

    func versionPaths() throws -> [String] {
        try files.list(BoardFiles.versions).filter(isVersion)
            .map { $0.hasSuffix(BoardSeal.suffix) ? String($0.dropLast(BoardSeal.suffix.count)) : $0 }
    }

    func isVersion(_ location: String) -> Bool {
        location.hasSuffix(key == nil ? ".json" : ".json" + BoardSeal.suffix)
    }

    private static func versionPath(_ id: UUID) -> String { "\(BoardFiles.versions)/\(id.uuidString).json" }

    /// Chunks, pictures and half-written files; anything else in `objects/` is left alone.
    static func isCollectable(_ location: String) -> Bool {
        if location.hasSuffix(".tmp") { return true }
        let file = location.dropFirst(BoardFiles.objects.count + 1)
        guard let dot = file.firstIndex(of: ".") else { return false }
        let kinds = [".json", ".bin"]
        return (kinds + kinds.map { $0 + BoardSeal.suffix }).contains(String(file[dot...]))
            && isObjectName(file[..<dot])
    }

    /// Paths of the files that `manifest` needs.
    static func objects(usedBy manifest: Manifest) -> [String] {
        let chunks = manifest.items.compactMap { entry in entry.ink.map(chunkPath) }
        let items = manifest.items.compactMap { entry in entry.content.map { Item(content: $0) } }
        // `Board.assets` is the one list of which items keep files.
        return chunks + Board(title: "", items: items).assets.map(assetPath)
    }
}
