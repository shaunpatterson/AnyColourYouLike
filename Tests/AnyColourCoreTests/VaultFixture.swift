import Foundation
import Synchronization
import Testing

@testable import AnyColourCore

/// A library holding a board on which everything that can carry a secret does.
struct VaultFixture {
    static let password = "correct horse"
    /// Words on the board, in its history, its files and its tags. Its title is one of them.
    static let secrets = [
        "Zanzibar", "salary-note", "ink-kind", "picture-bytes", "attachment-name", "layer-name", "scene-name",
        "version-label", "older-note", "tag-word", "cell-words", "checklist-words", "link-address", "comment-words",
    ]

    let root = FileManager.default.temporaryDirectory.appending(path: "vault-\(UUID())")

    func library() throws -> Library { try Library(root: root) }

    func remove() { try? FileManager.default.removeItem(at: root) }

    func board(in library: Library) async throws -> Board {
        var board = try await library.create(title: "Zanzibar")
        let store = await library.store(for: board.id)
        board.items = [memo("older-note")]
        try await library.save(board)
        try await library.snapshot(board.id, label: "version-label")
        let picture = try await store.addAsset(Data("picture-bytes".utf8))
        let point = StrokePoint(
            x: 1, y: 2, timeOffset: 0, width: 3, height: 3, opacity: 1, force: 1, azimuth: 0, altitude: 1,
            secondaryScale: 1, threshold: 0)
        let stroke = Stroke(inkType: "ink-kind", color: .black, createdAt: 0, randomSeed: 1, points: [point])
        let frame = Rect(x: 0, y: 0, width: 9, height: 9)
        board.items = [
            memo("salary-note"), Item(content: .ink([stroke])),
            Item(content: .file(FileCard(frame: frame, asset: picture, name: "attachment-name"))),
            Self.table(frame), Self.checklist(frame),
        ]
        board.items[0].meta.comment = "comment-words"
        board.layers = [Layer(name: "layer-name")]
        board.scenes = [BoardScene(name: "scene-name", rect: frame)]
        try await library.save(board)
        try await library.setTags(board.id, ["tag-word"])
        return board
    }

    private static func table(_ frame: Rect) -> Item {
        var table = Table(frame: frame, rows: 1, columns: 2)
        table[0, 1] = "cell-words"
        return Item(content: .table(table))
    }

    private static func checklist(_ frame: Rect) -> Item {
        let text = "checklist-words"
        var rich = RichText(text)
        rich.setLink("https://link-address.example", in: 0..<4)
        rich.setList(.checklist, lines: 0...0)
        var content = Item.Content.text(TextBox(frame: frame, text: text))
        content.richText = rich
        return Item(content: content)
    }

    /// A board that has been encrypted and is locked.
    func locked(in library: Library) async throws -> Board {
        let board = try await board(in: library)
        _ = try await library.encrypt(board.id, password: Self.password)
        await library.release(board.id)
        return board
    }
}

func memo(_ text: String) -> Item {
    Item(content: .sticky(Sticky(frame: Rect(x: 0, y: 0, width: 80, height: 80), text: text)))
}

/// Every file under `folder`, by its path from there.
func allFiles(in folder: URL) throws -> [String: Data] {
    var files: [String: Data] = [:]
    let names = try #require(FileManager.default.enumerator(atPath: folder.path))
    for case let name as String in names {
        let url = folder.appending(path: name)
        if try url.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile == true {
            files[name] = try Data(contentsOf: url)
        }
    }
    return files
}

/// The secrets that can be read in any file or file name under `folder`, and where.
func leaks(in folder: URL) throws -> [String] { try leaks(in: folder, except: []) }

func leaks(in folder: URL, except allowed: Set<String>) throws -> [String] {
    try allFiles(in: folder).flatMap { path, data in
        VaultFixture.secrets.filter { secret in
            !allowed.contains(secret) && (path.contains(secret) || data.contains(Data(secret.utf8)))
        }
        .map { "\($0) in \(path)" }
    }
}

/// Copies a library as it is on disk at each step of what is done to it: what a killed app would leave.
final class CrashCamera: Sendable {
    let folder = FileManager.default.temporaryDirectory.appending(path: "crash-\(UUID())")
    private let count = Mutex(0)
    private let root: URL

    init(root: URL) throws {
        self.root = root
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    deinit { try? FileManager.default.removeItem(at: folder) }

    var pictures: [URL] {
        get throws { try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil) }
    }

    func take() {
        let number = count.withLock {
            $0 += 1
            return $0
        }
        do { try FileManager.default.copyItem(at: root, to: folder.appending(path: "\(number)")) } catch {
            Issue.record(error)
        }
    }
}

extension Library {
    func watch(_ step: @escaping BoardStore.Watcher) { watcher = step }

    func film(with camera: CrashCamera) { watcher = { _ in camera.take() } }
}
