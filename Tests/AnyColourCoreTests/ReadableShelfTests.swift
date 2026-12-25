import Foundation
import Testing

@testable import AnyColourCore

/// A library, a folder for its readable copies, and copies that say what they are told to.
private final class Shelf {
    let base = FileManager.default.temporaryDirectory.appending(path: "shelf-\(UUID().uuidString)")
    let library: Library
    private(set) var shelf: ReadableShelf
    var folder: URL { base.appending(path: "Folder") }
    var file: URL { base.appending(path: "Notes/record.json") }
    var names: [String] { get throws { try FileManager.default.contentsOfDirectory(atPath: folder.path).sorted() } }

    init() throws {
        library = try Library(root: base.appending(path: "Library"))
        shelf = ReadableShelf(library: library, file: base.appending(path: "Notes/record.json"))
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    deinit { try? FileManager.default.removeItem(at: base) }

    func relaunch() { shelf = ReadableShelf(library: library, file: file) }

    func board(_ title: String) async throws -> UUID { try await library.create(title: title).id }

    func put(_ id: UUID, _ text: String) async throws {
        let info = try #require(await library.info(id))
        let made = base.appending(path: "made")
        try Data(text.utf8).write(to: made)
        try await shelf.begin(in: folder)
        try await shelf.put(made, for: info, as: .pdf, in: folder)
    }

    func text(_ name: String) throws -> String {
        try String(contentsOf: folder.appending(path: name), encoding: .utf8)
    }

    func record() throws -> ReadableRecord { try #require(ReadableRecord(Data(contentsOf: file))) }
}

@Suite struct ReadableShelfTests {
    @Test func onlyWhatChangedIsDue() async throws {
        let shelf = try Shelf()
        let (one, two) = (try await shelf.board("One"), try await shelf.board("Two"))
        #expect(await shelf.shelf.due(as: .pdf, except: nil).map(\.id) == [two, one])
        #expect(await shelf.shelf.due(as: .pdf, except: two).map(\.id) == [one])
        try await shelf.put(one, "1")
        try await shelf.put(two, "2")
        shelf.relaunch()
        #expect(await shelf.shelf.due(as: .pdf, except: nil).isEmpty)
        #expect(await shelf.shelf.due(as: .markdown, except: nil).count == 2)
        try await shelf.library.rename(one, to: "one")
        #expect(await shelf.shelf.due(as: .pdf, except: nil).map(\.id) == [one])
        try await shelf.put(one, "1")
        #expect(try shelf.names == ["Two.pdf", "one.pdf"], "only the capital differs")

        // Somebody threw it away.
        try FileManager.default.removeItem(at: shelf.folder.appending(path: "Two.pdf"))
        try await shelf.shelf.begin(in: shelf.folder)
        #expect(await shelf.shelf.due(as: .pdf, except: nil).map(\.id) == [two])
    }

    /// Between any two steps, what is there is whole, and is known for ours when the app comes back.
    @Test func aStopRightAfterAFileGotItsNameLosesNothing() async throws {
        let shelf = try Shelf()
        let id = try await shelf.board("Plan")
        try await shelf.put(id, "old")
        let old = try shelf.record()
        var stopped = old
        let new = BoardStore.hash(Data("new".utf8))
        stopped.copies[id]?.file?.sums.append(new)
        stopped.leftovers = [.init(name: "Plan 2.pdf", sums: [new])]
        for name in ["Plan.pdf", "Plan 2.pdf"] {
            try Data("new".utf8).write(to: shelf.folder.appending(path: name))
        }
        try Data("ne".utf8).write(to: shelf.folder.appending(path: old.staged))
        try JSONEncoder().encode(stopped).write(to: shelf.file)
        shelf.relaunch()
        try await shelf.put(id, "newer")
        #expect(try shelf.names == ["Plan.pdf"])
        #expect(try shelf.text("Plan.pdf") == "newer")
    }

    @Test func withoutItsRecordTheAppTakesNoFileForItsOwn() async throws {
        let shelf = try Shelf()
        let id = try await shelf.board("Plan")
        try await shelf.put(id, "old")
        for record in ["spoilt", nil] {
            if let record {
                try Data(record.utf8).write(to: shelf.file)
                shelf.relaunch()
            } else {
                try await shelf.shelf.forget()
            }
            try await shelf.put(id, "new")
        }
        #expect(try shelf.names == ["Plan 2.pdf", "Plan 3.pdf", "Plan.pdf"])
        #expect(try shelf.text("Plan.pdf") == "old")

        // Nor does it follow a name that leads out of the folder.
        let mine = shelf.base.appending(path: "mine")
        try Data("mine".utf8).write(to: mine)
        var record = ReadableRecord()
        record.leftovers = [.init(name: "../mine", sums: [BoardStore.hash(Data("mine".utf8))])]
        try JSONEncoder().encode(record).write(to: shelf.file)
        shelf.relaunch()
        try await shelf.shelf.begin(in: shelf.folder)
        #expect(FileManager.default.fileExists(atPath: mine.path))
    }

    @Test func aBoardLockedWhileItsCopyWasMadeGetsNone() async throws {
        let shelf = try Shelf()
        let id = try await shelf.board("Plan")
        let info = try #require(await shelf.library.info(id))
        try await shelf.library.setLocked(id, true)
        let made = shelf.base.appending(path: "made")
        try Data("secret".utf8).write(to: made)
        try await shelf.shelf.put(made, for: info, as: .pdf, in: shelf.folder)
        #expect(try shelf.names.isEmpty)
    }

    /// Only iCloud Drive can look into it, so it is neither replaced nor deleted yet.
    @Test func aCopyThatIsStillToBeDownloadedIsWaitedFor() async throws {
        let shelf = try Shelf()
        let id = try await shelf.board("Plan")
        try await shelf.put(id, "old")
        let (url, elsewhere) = (
            shelf.folder.appending(path: "Plan.pdf"), shelf.folder.appending(path: ".Plan.pdf.icloud")
        )
        try FileManager.default.moveItem(at: url, to: elsewhere)
        await #expect(throws: ReadableShelf.Delay.downloading) { try await shelf.put(id, "new") }
        try await shelf.library.deletePermanently(id)
        try await shelf.shelf.follow(onlyLocked: false)
        try await shelf.shelf.begin(in: shelf.folder)
        #expect(await shelf.shelf.leftovers == 1)
        #expect(ReadableShelf.Delay.downloading.errorDescription?.contains("downloaded") == true)

        try FileManager.default.moveItem(at: elsewhere, to: url)
        try await shelf.shelf.begin(in: shelf.folder)
        #expect(try await shelf.shelf.leftovers == 0 && shelf.names.isEmpty)
    }

    @Test func aFolderThatMayNotBeWrittenToKeepsWhatItHas() async throws {
        let shelf = try Shelf()
        let id = try await shelf.board("Plan")
        try await shelf.put(id, "old")
        chmod(shelf.folder.path, 0o555)
        defer { chmod(shelf.folder.path, 0o755) }
        await #expect(throws: (any Error).self) { try await shelf.put(id, "new") }
        #expect(try shelf.names == ["Plan.pdf"] && shelf.text("Plan.pdf") == "old")
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: shelf.folder.path)
        try await shelf.put(id, "new")
        #expect(try shelf.names == ["Plan.pdf"] && shelf.text("Plan.pdf") == "new")
    }
}
