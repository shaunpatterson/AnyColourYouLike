import Foundation
import Synchronization
import Testing

@testable import AnyColourCore

private final class Clock: Sendable {
    private let time = Mutex(Date(timeIntervalSince1970: 1_800_000_000))

    var now: Date { time.withLock { $0 } }

    func advance(minutes: Double) { time.withLock { $0 += minutes * 60 } }
}

private func ink(x: Double) -> Item {
    let point = StrokePoint(
        x: x, y: 2, timeOffset: 0, width: 3, height: 3, opacity: 1, force: 1,
        azimuth: 0, altitude: 1, secondaryScale: 1, threshold: 0)
    let stroke = Stroke(inkType: "com.apple.ink.pen", color: .black, createdAt: 0, randomSeed: 1, points: [point])
    return Item(content: .ink([stroke]))
}

private func picture(_ asset: String) -> Item {
    Item(content: .picture(Picture(frame: Rect(x: 0, y: 0, width: 10, height: 10), asset: asset)))
}

private struct Fixture {
    let root = FileManager.default.temporaryDirectory.appending(path: "history-\(UUID())")
    let clock = Clock()

    /// A new `Library` on the same folder is what the next launch of the app sees.
    func library() throws -> Library {
        try Library(root: root) { [clock] in clock.now }
    }

    func remove() { try? FileManager.default.removeItem(at: root) }

    /// A saved board holding one stroke and one picture.
    func drawing(in library: Library) async throws -> Board {
        var board = try await library.create(title: "Plan")
        let asset = try await library.store(for: board.id).addAsset(Data("pixels".utf8))
        board.items = [ink(x: 1), picture(asset)]
        try await library.save(board)
        return board
    }
}

private func objectNames(_ library: Library, _ board: UUID) throws -> Set<String> {
    let url = library.packageURL(for: board).appending(path: "objects")
    return Set(try FileManager.default.contentsOfDirectory(atPath: url.path))
}

@Suite struct HistoryTests {
    @Test func restoringBringsBackTheVersionAndCanItselfBeUndone() async throws {
        let fixture = Fixture()
        defer { fixture.remove() }
        let library = try fixture.library()
        let original = try await fixture.drawing(in: library)
        fixture.clock.advance(minutes: 1)
        try await library.snapshot(original.id, label: "before tidy")
        var edited = original
        edited.title = "Tidied"
        edited.items.removeFirst()
        fixture.clock.advance(minutes: 1)
        try await library.save(edited)

        let version = try #require(try await library.versions(of: original.id).first { $0.label == "before tidy" })
        #expect(version.itemCount == 2)
        fixture.clock.advance(minutes: 1)
        #expect(try await library.restore(version: version.id, of: original.id) == original)
        #expect(try await fixture.library().open(original.id) == original)
        #expect(await library.boards().map(\.title) == ["Plan"])

        let undo = try #require(try await library.versions(of: original.id).first)
        #expect(undo.date == fixture.clock.now)
        #expect(try await library.restore(version: undo.id, of: original.id) == edited)
    }

    @Test func savingKeepsTheReplacedBoardAtMostEveryFiveMinutes() async throws {
        let fixture = Fixture()
        defer { fixture.remove() }
        let library = try fixture.library()
        var board = try await library.create(title: "b")

        func saveAnotherStroke(after minutes: Double) async throws -> [Int] {
            fixture.clock.advance(minutes: minutes)
            board.items.append(ink(x: Double(board.items.count)))
            try await library.save(board)
            return try await library.versions(of: board.id).map(\.itemCount)
        }

        #expect(try await saveAnotherStroke(after: 0) == [0])
        #expect(try await saveAnotherStroke(after: 4) == [0])
        #expect(try await saveAnotherStroke(after: 2) == [2, 0])
        #expect(try await saveAnotherStroke(after: 5) == [2, 0])
        #expect(try await saveAnotherStroke(after: 1) == [4, 2, 0])
        // The age of the newest version is remembered across launches.
        fixture.clock.advance(minutes: 1)
        try await fixture.library().save(board)
        #expect(try await library.versions(of: board.id).count == 3)
    }

    @Test func onlyTheFiftyNewestUnlabelledVersionsAreKept() async throws {
        let fixture = Fixture()
        defer { fixture.remove() }
        let library = try fixture.library()
        let board = try await library.create(title: "b")
        try await library.snapshot(board.id, label: "keep me")
        var dates: [Date] = []
        for _ in 0..<52 {
            fixture.clock.advance(minutes: 1)
            dates.append(fixture.clock.now)
            try await library.snapshot(board.id, label: nil)
        }
        let versions = try await library.versions(of: board.id)
        #expect(versions.filter { $0.label == nil }.map(\.date) == dates.suffix(50).reversed())
        #expect(versions.last?.label == "keep me")
    }

    @Test func openingDeletesOnlyWhatNoVersionOrBoardUses() async throws {
        let fixture = Fixture()
        defer { fixture.remove() }
        let library = try fixture.library()
        var board = try await fixture.drawing(in: library)
        try await library.snapshot(board.id, label: "with picture")
        let versioned = try objectNames(library, board.id)
        // Drawn and erased between two versions, so nothing remembers it.
        let unused = try await library.store(for: board.id).addAsset(Data("never placed".utf8))
        board.items = [ink(x: 7)]
        try await library.save(board)
        board.items = [ink(x: 8)]
        try await library.save(board)
        let current = try objectNames(library, board.id).subtracting(versioned)
        #expect(current.count == 3)

        // Still the same session: undo could bring any of it back.
        _ = try await library.open(board.id)
        #expect(try objectNames(library, board.id) == versioned.union(current))

        let relaunched = try fixture.library()
        _ = try await relaunched.open(board.id)
        let left = try objectNames(relaunched, board.id)
        #expect(left.isSuperset(of: versioned))
        #expect(left.count == versioned.count + 1)
        #expect(!left.contains("\(unused).bin"))
        let version = try #require(try await relaunched.versions(of: board.id).first { $0.label != nil })
        #expect(try await relaunched.restore(version: version.id, of: board.id).items.count == 2)
    }

    @Test func openingClearsHalfWrittenFilesAndLeavesStrangersAlone() async throws {
        let fixture = Fixture()
        defer { fixture.remove() }
        let library = try fixture.library()
        let board = try await fixture.drawing(in: library)
        let kept = try objectNames(library, board.id)
        let strangers: Set = ["notes.json", "\(String(repeating: "a", count: 64)).txt", "README"]
        for name in strangers.union([".half-written.tmp"]) {
            try Data("x".utf8).write(to: library.packageURL(for: board.id).appending(path: "objects/\(name)"))
        }
        #expect(try await fixture.library().open(board.id) == board)
        #expect(try objectNames(library, board.id) == kept.union(strangers))
    }

    @Test func aVersionFromANewerAppIsNotRestoredAndKeepsItsFiles() async throws {
        let fixture = Fixture()
        defer { fixture.remove() }
        let library = try fixture.library()
        var board = try await fixture.drawing(in: library)
        try await library.snapshot(board.id, label: "newer")
        let version = try #require(try await library.versions(of: board.id).first)
        let file = library.packageURL(for: board.id).appending(path: "versions/\(version.id).json")
        let text = try String(contentsOf: file, encoding: .utf8)
        try Data(text.replacing("\"version\":1", with: "\"version\":2").utf8).write(to: file)
        board.items = []
        try await library.save(board)
        let names = try objectNames(library, board.id)

        let relaunched = try fixture.library()
        #expect(try await relaunched.open(board.id) == board)
        #expect(try objectNames(library, board.id) == names, "nobody can say what the version needs")
        await #expect(throws: BoardStoreError.unsupportedVersion(2)) {
            try await relaunched.restore(version: version.id, of: board.id)
        }
        #expect(try await relaunched.open(board.id) == board)
    }

    @Test func aPictureAddedBeforeItsItemIsSavedSurvivesReopening() async throws {
        let fixture = Fixture()
        defer { fixture.remove() }
        let board = try await fixture.drawing(in: try fixture.library())
        // Added to an open board, or by sync to one that has not been opened yet.
        for isOpen in [true, false] {
            let library = try fixture.library()
            if isOpen { _ = try await library.open(board.id) }
            let asset = try await library.store(for: board.id).addAsset(Data("just inserted".utf8))
            _ = try await library.open(board.id)
            #expect(try await library.store(for: board.id).asset(asset) == Data("just inserted".utf8))
        }
    }

    @Test func aSharedPackageImportsAsANewBoard() async throws {
        let fixture = Fixture()
        let other = Fixture()
        defer {
            fixture.remove()
            other.remove()
        }
        let sender = try other.library()
        let sent = try await other.drawing(in: sender)
        let library = try fixture.library()
        let folder = try await library.createFolder(name: "Inbox")

        let imported = try await library.importPackage(at: sender.packageURL(for: sent.id), folder: folder.id)

        #expect(imported.id != sent.id)
        #expect(imported.title == "Plan")
        #expect(imported.items == sent.items)
        let reopened = try fixture.library()
        #expect(try await reopened.open(imported.id) == imported)
        #expect(await reopened.boards().map(\.folder) == [folder.id])
        for asset in imported.assets {
            #expect(try await reopened.store(for: imported.id).asset(asset) == Data("pixels".utf8))
        }
    }

    enum Tampering: CaseIterable {
        case alteredChunk, linkedPicture, linkedManifest, linkedObjects, linkedPackage, missingPicture, escapingName
        case lyingTable
    }

    @Test(arguments: Tampering.allCases)
    func aTamperedPackageIsRejectedAndLeavesNothingBehind(_ tampering: Tampering) async throws {
        let fixture = Fixture()
        let other = Fixture()
        defer {
            fixture.remove()
            other.remove()
        }
        let sender = try other.library()
        let sent = try await other.drawing(in: sender)
        let package = sender.packageURL(for: sent.id)
        try tamper(package, tampering, outside: other.root.appending(path: "outside"))
        let library = try fixture.library()

        await #expect(throws: (any Error).self) {
            try await library.importPackage(at: package, folder: nil)
        }
        #expect(await library.boards().isEmpty)
        #expect(try FileManager.default.contentsOfDirectory(atPath: fixture.root.path).isEmpty)
    }

    private func tamper(_ package: URL, _ tampering: Tampering, outside: URL) throws {
        let files = FileManager.default
        let objects = package.appending(path: "objects")
        let names = try files.contentsOfDirectory(atPath: objects.path)
        let chunk = objects.appending(path: try #require(names.first { $0.hasSuffix(".json") }))
        let asset = objects.appending(path: try #require(names.first { $0.hasSuffix(".bin") }))
        let manifest = package.appending(path: "manifest.json")

        // The target holds the right bytes, so only the link itself is wrong.
        func replaceWithLink(_ url: URL) throws {
            try files.moveItem(at: url, to: outside)
            try files.createSymbolicLink(at: url, withDestinationURL: outside)
        }
        func edit(_ old: String, _ new: String) throws {
            let text = try String(contentsOf: manifest, encoding: .utf8)
            try #require(text.contains(old))
            try Data(text.replacing(old, with: new).utf8).write(to: manifest)
        }

        switch tampering {
        case .alteredChunk: try Data("[]".utf8).write(to: chunk)
        case .linkedPicture: try replaceWithLink(asset)
        case .linkedManifest: try replaceWithLink(manifest)
        case .linkedObjects: try replaceWithLink(objects)
        case .linkedPackage: try replaceWithLink(package)
        case .missingPicture: try files.removeItem(at: asset)
        case .escapingName: try edit(asset.deletingPathExtension().lastPathComponent, "../../library")
        case .lyingTable:
            let table = Item(content: .table(Table(frame: Rect(x: 0, y: 0, width: 9, height: 9), rows: 1, columns: 1)))
            var entry = try #require(String(bytes: try JSONEncoder().encode(table.content), encoding: .utf8))
            entry = entry.replacing("\"rows\":1", with: "\"rows\":9")
            try edit("\"items\":[", "\"items\":[{\"id\":\"\(table.id)\",\"locked\":false,\"content\":\(entry)},")
        }
    }
}
