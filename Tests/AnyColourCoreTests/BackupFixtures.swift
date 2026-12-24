import Foundation
import Synchronization
import Testing

@testable import AnyColourCore

/// A library, a folder to back it up to, and a clock the test moves.
final class BackupFixture {
    /// Tells the time from any thread.
    final class Clock: Sendable {
        private let time = Mutex(Date(timeIntervalSince1970: 1_800_000_000))
        var now: Date { time.withLock(\.self) }

        func pass(_ seconds: TimeInterval) { time.withLock { $0 += seconds } }
    }

    static let day: TimeInterval = 24 * 60 * 60

    let base = FileManager.default.temporaryDirectory.appending(path: "backup-\(UUID().uuidString)")
    var folder: URL { base.appending(path: "Chosen") }
    let clock = Clock()
    let library: Library
    var options = LibraryBackup.Options(maker: UUID(), keep: 5, includesLocked: false)

    var engine: LibraryBackup { LibraryBackup(library) }

    init() throws {
        library = try Library(root: base.appending(path: "Library")) { [clock] in clock.now }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    deinit {
        chmod(folder.path, 0o755)
        try? FileManager.default.removeItem(at: base)
    }

    @discardableResult
    func board(_ title: String, _ names: String...) async throws -> UUID {
        var board = try await library.create(title: title)
        board.items = sharedShapes(names).items + [Item(content: .ink([sharedStroke]))]
        try await library.save(board)
        return board.id
    }

    @discardableResult
    func backUp() async throws -> Backup { try await backUp { _ in } }

    @discardableResult
    func backUp(progress: @escaping ProgressReport) async throws -> Backup {
        clock.pass(Self.day)
        return try await engine.make(in: folder, options, progress: progress)
    }

    func backups() async throws -> [Backup] { try await LibraryBackup.list(in: folder).backups }

    /// Names in the chosen folder.
    func names() throws -> [String] { try FileManager.default.contentsOfDirectory(atPath: folder.path).sorted() }

    /// Damages a file that is named after what is in it.
    func spoil(_ id: UUID, _ ending: String, in packages: URL) throws {
        let objects = packages.appending(path: "\(id.uuidString).anycolour/objects")
        let name = try #require(
            FileManager.default.contentsOfDirectory(atPath: objects.path).first { $0.hasSuffix(ending) })
        try Data("spoilt".utf8).write(to: objects.appending(path: name))
    }
}

private let sharedStroke = Stroke(
    inkType: "com.apple.ink.pen", color: .black, createdAt: 0, randomSeed: 1,
    points: (0..<5).map { i in
        StrokePoint(
            x: Double(i), y: 0, timeOffset: 0, width: 2, height: 2, opacity: 1, force: 1, azimuth: 0, altitude: 1,
            secondaryScale: 1, threshold: 0)
    })

extension Board {
    /// The same board but for which one it is.
    func called(_ id: UUID) -> Self {
        var board = self
        board.id = id
        return board
    }
}
