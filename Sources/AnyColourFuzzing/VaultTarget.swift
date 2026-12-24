import AnyColourCore
import Foundation

/// Encrypted boards that were altered on the disk.
@MainActor
enum VaultTarget {
    /// One board, encrypted once in each process, as working out a key from a password is slow on purpose.
    private struct Sample {
        var board: Board
        var key: BoardKey
        /// By path inside the library.
        var files: [String: Data]
    }

    private static let password = "correct horse"
    private static var sample: Sample?

    static func vault(_ choices: Choices, _ folder: URL) async throws {
        let whole = try await made(in: folder.appending(path: "First"))
        let root = folder.appending(path: "Library")
        var files = whole.files
        let isHarmed = choices.below(20) > 0
        if isHarmed { try harm(&files, choices) }
        for (path, data) in files {
            let file = root.appending(path: path)
            try FileManager.default.createDirectory(
                at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            try data.put(at: file)
        }
        do {
            let library = try Library(root: root)
            if choices.once(in: 10) {
                try await library.unlock(whole.board.id, password: password)
            } else {
                try await library.unlock(whole.board.id, with: whole.key)
            }
            _ = try? await library.versions(of: whole.board.id)
            let opened = try await library.open(whole.board.id)
            try require(try Checks.same(opened, whole.board), "an altered board was opened as if it were whole")
        } catch let error as Broken { throw error } catch {
            try require(isHarmed, "an encrypted board did not open: \(error)")
        }
    }

    private static func harm(_ files: inout [String: Data], _ choices: Choices) throws {
        let path = choices.pick(files.keys.sorted())
        guard let data = files[path] else { return }
        choices.note("harming \(path)")
        switch choices.below(4) {
        case 0: files[path] = nil
        // One file in the place of another.
        case 1: files[path] = files[choices.pick(files.keys.sorted())]
        case 2 where path.hasSuffix("json"): files[path] = try choices.damaged(data)
        default: files[path] = choices.damagedBytes(data)
        }
    }

    private static func made(in root: URL) async throws -> Sample {
        if let sample { return sample }
        let library = try Library(root: root)
        var board = Choices(seed: 5).board()
        board.id = try await library.create(title: board.title).id
        try await library.save(board)
        let key = try await library.encrypt(board.id, password: password).key
        var files: [String: Data] = [:]
        for path in try FileManager.default.subpathsOfDirectory(atPath: root.path) {
            files[path] = try? Data(contentsOf: root.appending(path: path))
        }
        let made = Sample(board: board, key: key, files: files)
        sample = made
        return made
    }
}
