import Foundation

@testable import AnyColourCore

/// A library with boards that hold large files, and a clock the test moves. The files are not real pictures: what is
/// smaller about a copy does not matter here.
final class StorageFixture: Sendable {
    static let password = "correct horse"

    let root = FileManager.default.temporaryDirectory.appending(path: "storage-\(UUID())")
    let clock = BackupFixture.Clock()
    let library: Library

    init() throws { library = try Library(root: root) { [clock] in clock.now } }

    deinit { try? FileManager.default.removeItem(at: root) }

    static func kind(_ name: String) -> StoragePart {
        ["film.mov": .video, "talk": .sound, "paper.pdf": .pdfs][name] ?? .files
    }

    /// Bytes that are the same for the same letter, and take `kilobytes`.
    static func bytes(_ letter: Character, _ kilobytes: Int) -> Data {
        Data(repeating: letter.asciiValue ?? 0, count: kilobytes << 10)
    }

    static func picture(_ asset: String, x: Double) -> Item {
        Item(content: .picture(Picture(frame: Rect(x: x, y: 0, width: 100, height: 100), asset: asset)))
    }

    static func file(_ asset: String, _ name: String) -> Item {
        let frame = Rect(x: 0, y: 200, width: 100, height: 100)
        return Item(content: .file(FileCard(frame: frame, asset: asset, name: name)))
    }

    /// A board with these pictures, each in a file of 100 KB, and nothing in its history.
    func board(_ letters: String) async throws -> Board {
        var board = try await library.create(title: letters)
        let store = await library.store(for: board.id)
        for (place, letter) in letters.enumerated() {
            let asset = try await store.addAsset(Self.bytes(letter, 100))
            board.items.append(Self.picture(asset, x: Double(place) * 200))
        }
        try await store.save(board)
        return board
    }

    /// Everything on the board to a tenth of its size, as the app does it.
    @discardableResult
    func shrink(_ id: UUID, removingBefore cutoff: Date?) async throws -> SmallerOutcome {
        try await shrink(id, removingBefore: cutoff) { Self.smaller($0) }
    }

    @discardableResult
    func shrink(
        _ id: UUID, removingBefore cutoff: Date?, make: @Sendable (StoredFile) async throws -> Data?
    ) async throws -> SmallerOutcome {
        await library.hold(id)
        let survey = try await survey(id)
        let result = try await library.makeSmaller(id, survey.storage.files, removingBefore: cutoff, make: make)
        await library.release(id)
        return result
    }

    static func smaller(_ file: StoredFile) -> Data {
        Data((file.asset.prefix(8) + String(repeating: "s", count: 10 << 10)).utf8)
    }

    func survey(_ id: UUID) async throws -> StorageSurvey { try await library.survey(of: id, kind: Self.kind) }

    /// Bytes of all the files of a board, found without the app's help.
    func size(of id: UUID) throws -> Int {
        try allFiles(in: library.packageURL(for: id)).values.reduce(0) { $0 + $1.count }
    }

    /// The first letter of each picture file, as it was made by `board` or by `smaller`.
    func sizes(of board: Board, in library: Library) async throws -> [Int] {
        var sizes: [Int] = []
        for asset in board.assets { sizes.append(try await library.store(for: board.id).asset(asset).count >> 10) }
        return sizes
    }
}
