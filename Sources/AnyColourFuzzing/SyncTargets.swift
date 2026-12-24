import AnyColourCore
import Compression
import Foundation

/// Devices that share a folder other programs can write in.
@MainActor
enum SyncTargets {
    static func sync(_ choices: Choices, _ folder: URL) async throws {
        let shared = folder.appending(path: "Shared")
        try FileManager.default.createDirectory(at: shared, withIntermediateDirectories: true)
        var devices = try ["One", "Two"].map { try Device(folder.appending(path: $0), shared) }
        for _ in 0...choices.below(2) { try await devices[0].makeBoard(choices) }
        for device in devices { try await device.sync() }
        var isHarmed = false
        try await choices.several(upTo: 8) {
            let who = choices.below(2)
            switch choices.below(5) {
            case 0, 1: try await devices[who].edit(choices)
            case 2: try await devices[who].sync()
            case 3: try await devices[who].rearrange(choices)
            default:
                isHarmed = true
                try harm(shared, devices, choices)
                devices[who] = try Device(devices[who].root, shared)
            }
        }
        for _ in 0..<3 { for device in devices { try await device.sync() } }
        let boards = try await [devices[0].boards(), devices[1].boards()]
        if !isHarmed {
            try require(boards[0].keys == boards[1].keys, "two devices have different boards")
            for (id, board) in boards[0] {
                let other = boards[1][id] ?? board
                try require(
                    try Checks.same(board, other), "a board differs between devices: \(Checks.difference(board, other))"
                )
            }
        }
    }

    /// Damages one of the files in the shared folder, or what a device remembers.
    private static func harm(_ shared: URL, _ devices: [Device], _ choices: Choices) throws {
        let files =
            [shared, devices[0].memory, devices[1].memory].flatMap { folder -> [URL] in
                let all = FileManager.default.enumerator(at: folder, includingPropertiesForKeys: nil)
                return (all?.allObjects as? [URL] ?? []).filter { !$0.hasDirectoryPath }
            }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
        guard !files.isEmpty else { return }
        let file = choices.pick(files)
        let data = try Data(contentsOf: file)
        choices.note("damaging \(file.lastPathComponent)")
        do { try harm(file, data, choices) } catch {
            // It was harmed before, and no longer says anything that could be changed.
            try choices.damagedBytes(data).put(at: file)
        }
    }

    private static func harm(_ file: URL, _ data: Data, _ choices: Choices) throws {
        if file.pathExtension == "json" {
            try choices.damagedFile(data).put(at: file)
        } else if choices.below(3) == 0 || file.pathExtension == "bin" {
            try choices.damagedBytes(data).put(at: file)
        } else if file.lastPathComponent == "index" {
            let body = try pack(choices.damaged(unpack(data.dropFirst(64))))
            try (Data(PackageFiles.name(of: body).utf8) + body).put(at: file)
        } else {
            try replaceBoard(at: file, data, choices)
        }
    }

    /// A board file is named by its contents, and the index next to it has to agree.
    private static func replaceBoard(at file: URL, _ data: Data, _ choices: Choices) throws {
        let body = try pack(choices.damaged(unpack(data)))
        let (old, new) = (file.deletingPathExtension().lastPathComponent, PackageFiles.name(of: body))
        let folder = file.deletingLastPathComponent()
        try body.put(at: folder.appending(path: "\(new).board"))
        let index = folder.appending(path: "index")
        guard let listed = try? Data(contentsOf: index) else { return }
        let text = try unpack(listed.dropFirst(64)).text.replacing(old, with: new)
        let packed = try pack(Data(text.utf8))
        try (Data(PackageFiles.name(of: packed).utf8) + packed).put(at: index)
    }

    private static func pack(_ data: Data) throws -> Data {
        var packed = Data()
        let filter = try OutputFilter(.compress, using: .zlib) { page in packed.append(page ?? Data()) }
        try filter.write(data)
        try filter.finalize()
        return packed
    }

    private static func unpack(_ data: Data) throws -> Data {
        var rest = Data(data)[...]
        let filter = try InputFilter<Data>(.decompress, using: .zlib) { count in
            defer { rest = rest.dropFirst(count) }
            return rest.isEmpty ? nil : Data(rest.prefix(count))
        }
        var whole = Data()
        while let page = try filter.readData(ofLength: 1 << 16), !page.isEmpty { whole.append(page) }
        return whole
    }
}

/// A library that syncs. Making another at the same place is a relaunch.
@MainActor
private struct Device {
    let root, shared: URL
    let library: Library
    let engine: LibrarySync
    var memory: URL { root.appending(path: "Sync") }

    init(_ root: URL, _ shared: URL) throws {
        (self.root, self.shared) = (root, shared)
        library = try Library(root: root)
        engine = LibrarySync(library: library, directory: root.appending(path: "Sync"))
    }

    func sync() async throws {
        do { _ = try await engine.sync(with: shared, screen: SyncScreen { _, _ in .notOpen }) } catch {
            throw Broken("syncing failed: \(error)")
        }
    }

    func makeBoard(_ choices: Choices) async throws {
        var board = choices.board(atMost: 5)
        board.id = try await library.create(title: "").id
        try await library.save(board)
    }

    func edit(_ choices: Choices) async throws {
        let boards = await library.boards(sortedBy: .title)
        guard !boards.isEmpty else { return }
        let editor = Editor(board: try await library.open(choices.pick(boards).id))
        choices.several(upTo: 4) { _ in EditingSteps.take(on: editor, choices) }
        try Checks.canBeRead(editor.board, "on a synced board")
        try await library.save(editor.board)
    }

    func rearrange(_ choices: Choices) async throws {
        let boards = await library.boards(sortedBy: .title)
        guard !boards.isEmpty else { return }
        let id = choices.pick(boards).id
        switch choices.below(5) {
        case 0: try await library.setFavorite(id, true)
        case 1: try await library.setTags(id, [choices.words()])
        case 2: try await library.delete(id)
        case 3: try await library.deletePermanently(id)
        default: try await library.move(id, to: library.createFolder(name: choices.words()).id)
        }
    }

    /// Every live board. One that cannot be opened is broken, whatever was in the shared folder.
    func boards() async throws -> [UUID: Board] {
        var found: [UUID: Board] = [:]
        for info in await library.boards() {
            do { found[info.id] = try await library.open(info.id) } catch {
                throw Broken("a board can no longer be opened after syncing: \(error)")
            }
        }
        return found
    }
}
