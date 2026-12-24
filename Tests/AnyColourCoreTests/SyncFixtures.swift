import Foundation
import Testing

@testable import AnyColourCore

/// One folder that several devices share, on a clock the test moves.
final class SyncFixture {
    let base = FileManager.default.temporaryDirectory.appending(path: "sync-\(UUID())")
    var folder: URL { base.appending(path: "Shared") }
    var shared: URL { folder.appending(path: SyncFolder.name) }

    init() throws { try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true) }

    deinit { try? FileManager.default.removeItem(at: base) }

    func device(_ name: String) throws -> SyncDevice {
        try SyncDevice(root: base.appending(path: name), folder: folder)
    }

    /// Two devices that agree on one board.
    func pair() async throws -> (devices: (ipad: SyncDevice, mac: SyncDevice), id: UUID) {
        let (ipad, mac) = (try device("ipad"), try device("mac"))
        let id = try await ipad.newBoard("Plans", "a", "b")
        try await settle(ipad, mac)
        return ((ipad, mac), id)
    }

    /// Syncs everyone until they have all heard from each other.
    func settle(_ devices: SyncDevice...) async throws {
        for _ in 0..<3 { for device in devices { try await device.sync() } }
    }

    /// Every file in the shared folder: path, contents and when it was written.
    func contents() throws -> [String: [String]] {
        var result: [String: [String]] = [:]
        let files = FileManager.default.enumerator(
            at: shared, includingPropertiesForKeys: [.isRegularFileKey, .contentModificationDateKey])
        for case let url as URL in try #require(files) {
            let values = try url.resourceValues(forKeys: [.isRegularFileKey, .contentModificationDateKey])
            guard values.isRegularFile == true else { continue }
            let date = try #require(values.contentModificationDate).timeIntervalSinceReferenceDate
            result[url.path] = [BoardStore.hash(try Data(contentsOf: url)), "\(date)"]
        }
        return result
    }

    func files(ending suffix: String) throws -> [URL] {
        try contents().keys.filter { $0.hasSuffix(suffix) }.sorted().map { URL(filePath: $0) }
    }
}

/// A library and its memory of past syncs. Making another on the same folder is a relaunch.
struct SyncDevice {
    let root: URL
    let folder: URL
    let library: Library
    let engine: LibrarySync

    init(root: URL, folder: URL) throws {
        (self.root, self.folder) = (root, folder)
        library = try Library(root: root)
        engine = LibrarySync(library: library, directory: root.appending(path: "Sync"))
    }

    func relaunched() throws -> Self { try Self(root: root, folder: folder) }

    @discardableResult
    func sync() async throws -> SyncReport { try await engine.sync(with: folder, screen: .blank) }

    func edit(_ id: UUID, _ change: (inout Board) -> Void) async throws {
        var board = try await library.open(id)
        change(&board)
        try await library.save(board)
    }

    func board(_ id: UUID) async throws -> Board { try await library.open(id) }

    func names(_ id: UUID) async throws -> [String] { sharedTexts(try await board(id)).sorted() }

    func titles() async -> [String] { await library.boards(sortedBy: .title).map(\.title) }

    func deletedTitles() async -> [String] { await library.boards(deleted: true).map(\.title) }

    func info(_ id: UUID) async throws -> BoardInfo {
        let all = await library.boards() + library.boards(deleted: true)
        return try #require(all.first { $0.id == id })
    }

    /// The item names on every board kept because of a conflict.
    func conflicts(_ id: UUID) async throws -> [[String]] {
        var result: [[String]] = []
        for version in try await library.versions(of: id) where version.label?.hasPrefix("Sync Conflict") == true {
            result.append(sharedTexts(try await library.store(for: id).peek(version.id)).sorted())
        }
        return result
    }

    func newBoard(_ title: String, _ names: String...) async throws -> UUID {
        let id = try await library.create(title: title).id
        try await edit(id) { $0.items = sharedShapes(names).items }
        return id
    }
}

extension LibrarySync {
    func become(_ device: UUID) { state.device = device }
}

extension BoardStore {
    /// What a version holds, without making it current.
    func peek(_ version: UUID) throws -> Board {
        struct Kept: Decodable { var manifest: Manifest }
        let data = try Data(contentsOf: versionsURL.appending(path: "\(version.uuidString).json"))
        return try board(from: JSONDecoder().decode(Kept.self, from: data).manifest)
    }
}

extension Board {
    /// Renames the shape called `old`.
    mutating func reword(_ old: String, _ new: String) {
        for i in items.indices {
            guard case .shape(var shape) = items[i].content, shape.text == old else { continue }
            shape.text = new
            items[i].content = .shape(shape)
        }
    }

    mutating func remove(_ name: String) { items.removeAll { $0.text == name } }

    /// One change of any kind.
    mutating func scramble(_ step: Int, using random: inout ShuffleGenerator) {
        let kind = Int.random(in: 0..<4, using: &random)
        guard kind > 0, let at = items.indices.randomElement(using: &random) else {
            items.append(Item(content: sharedBox(Double(step), "new \(step)")))
            return
        }
        switch kind {
        case 1: items[at].content = sharedBox(Double(step), "changed \(step)")
        case 2: items.remove(at: at)
        default: items.shuffle(using: &random)
        }
    }
}
