import Foundation
import Testing

@testable import AnyColourCore

struct BackupTidyTests {
    private let files = FileManager.default

    @Test func onlyTheLastFewAreKept() async throws {
        let fixture = try BackupFixture()
        try await fixture.board("A", "a")
        fixture.options.keep = 2
        var made: [String] = []
        for _ in 0..<4 { made.append(try await fixture.backUp().url.lastPathComponent) }
        #expect(try fixture.names() == Array(made.suffix(2)))
    }

    @Test func nothingItDidNotMakeIsEverDeleted() async throws {
        let fixture = try BackupFixture()
        try await fixture.board("A", "a")
        fixture.options.keep = 1
        let mine = fixture.options

        // Another library's, one that was given a name, and a folder that only looks like a backup.
        fixture.options.maker = UUID()
        let theirs = try await fixture.backUp().url
        fixture.options = mine
        let renamed = fixture.folder.appending(path: "Before the move")
        try files.moveItem(at: try await fixture.backUp().url, to: renamed)
        let lookalike = fixture.folder.appending(path: "Any Colour You Like Backup 2020-01-01 at 00.00.00")
        try files.createDirectory(at: lookalike, withIntermediateDirectories: false)
        try Data("{}".utf8).write(to: lookalike.appending(path: "backup.json"))

        // One the person has put something in, and one with a folder replaced by a link to somewhere else.
        let shared = try await fixture.backUp().url
        let note = shared.appending(path: "Boards/note.txt")
        try Data("mine".utf8).write(to: note)
        let linked = try await fixture.backUp()
        let elsewhere = fixture.base.appending(path: "Elsewhere")
        let objects = linked.url.appending(path: BackupRecord.package(of: linked.boards[0].id) + "/objects")
        try files.moveItem(at: objects, to: elsewhere)
        try files.createSymbolicLink(at: objects, withDestinationURL: elsewhere)
        let outside = try files.contentsOfDirectory(atPath: elsewhere.path)

        let last = try await fixture.backUp().url
        #expect(try await LibraryBackup.list(in: theirs).backups.first?.isComplete == true)
        #expect(try await LibraryBackup.list(in: renamed).backups.first?.isComplete == true)
        #expect(files.fileExists(atPath: lookalike.appending(path: "backup.json").path))
        #expect(try files.subpathsOfDirectory(atPath: shared.path).sorted() == ["Boards", "Boards/note.txt"])
        #expect(try !outside.isEmpty && files.contentsOfDirectory(atPath: elsewhere.path) == outside)
        #expect(
            try await fixture.backups().filter { $0.hasOwnName && $0.record.maker == mine.maker }.map(\.url.path)
                == [last.path])
    }

    @Test func theLastCompleteOneOutlivesNewerOnesWithGaps() async throws {
        let fixture = try BackupFixture()
        let id = try await fixture.board("Precious", "a")
        try await fixture.board("Other", "b")
        fixture.options.keep = 2
        let whole = try await fixture.backUp()
        try fixture.spoil(id, ".json", in: fixture.base.appending(path: "Library"))
        for _ in 0..<4 { #expect(try await !fixture.backUp().isComplete) }
        let left = try await fixture.backups()
        #expect(left.count == 3 && left.last?.url.lastPathComponent == whole.url.lastPathComponent)
        // It still has the board as it was before the damage.
        let report = try await fixture.engine.restore(try #require(left.last), boards: [id]) { _ in }
        #expect(report.restored == 1)
    }
}
