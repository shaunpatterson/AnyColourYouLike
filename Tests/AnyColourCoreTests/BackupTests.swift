import Foundation
import Synchronization
import Testing

@testable import AnyColourCore

struct BackupTests {
    private let files = FileManager.default

    /// Restores every board, and returns the copies by title.
    private func restore(_ backup: Backup, in fixture: BackupFixture) async throws -> (
        LibraryBackup.RestoreReport, [String: BoardInfo]
    ) {
        let before = Set(await fixture.library.boards().map(\.id))
        let report = try await fixture.engine.restore(backup, boards: Set(backup.boards.map(\.id))) { _ in }
        let made = await fixture.library.boards().filter { !before.contains($0.id) }
        return (report, Dictionary(uniqueKeysWithValues: made.map { ($0.title, $0) }))
    }

    @Test func aRestoredBoardEqualsTheOriginalWithItsHistoryAndPlace() async throws {
        let fixture = try BackupFixture()
        let library = fixture.library
        let id = try await fixture.board("Plans", "a")
        let other = try await fixture.board("Index", "b")
        try await library.snapshot(id, label: "First")
        let first = try await library.open(id)
        let photo = try await library.store(for: id).addAsset(Data("photo".utf8))
        var board = first
        board.items.append(Item(content: .picture(Picture(frame: Rect(x: 0, y: 0, width: 9, height: 9), asset: photo))))
        let card = BoardCard(frame: Rect(x: 0, y: 0, width: 9, height: 9), board: other, title: "Index")
        board.items.append(Item(content: .board(card)))
        try await library.save(board)
        let work = try await library.createFolder(name: "Work")
        let year = try await library.createFolder(name: "2027", parent: work.id)
        try await library.move(id, to: year.id)
        try await library.setTags(id, ["urgent"])
        try await library.setFavorite(id, true)
        let backup = try await fixture.backUp()
        #expect(backup.isComplete && backup.boards.count == 2)

        // The library goes on. The backup does not hear of it.
        try await library.delete(other)
        try await library.deletePermanently(other)
        var later = board
        later.title = "Changed"
        try await library.save(later)
        let (report, copies) = try await restore(backup, in: fixture)

        #expect(report.restored == 2 && report.damaged.isEmpty)
        #expect(try await library.open(id) == later, "the board that is there already stays as it is")
        let copy = try #require(copies["Plans"])
        let index = try #require(copies["Index"])
        var expected = board.called(copy.id)
        guard case .board(var link) = expected.items[expected.items.count - 1].content else { return }
        link.board = index.id
        expected.items[expected.items.count - 1].content = .board(link)
        #expect(try await library.open(copy.id) == expected, "its card leads to the copy of the other board")
        #expect(try await library.store(for: copy.id).asset(photo) == Data("photo".utf8))
        #expect(copy.favorite && copy.tags == ["urgent"] && copy.id != id)

        let folders = await library.folders
        let names = sequence(first: copy.folder) { id in folders.first { $0.id == id }?.parent }
            .compactMap { id in folders.first { $0.id == id }?.name }
        #expect(names.prefix(2) == ["2027", "Work"] && names.count == 3 && names.last == report.folder)

        let version = try #require(try await library.versions(of: copy.id).first { $0.label == "First" })
        #expect(try await library.restore(version: version.id, of: copy.id) == first.called(copy.id))
        #expect(await library.boards().first { $0.id == copy.id }?.title == "Plans")
    }

    @Test func aBackupThatWasInterruptedSaysSoAndGivesBackWhatItHas() async throws {
        let fixture = try BackupFixture()
        for title in ["A", "B", "C", "D"] { try await fixture.board(title, title) }
        // What is on the disk half-way is what is left when the app is killed there.
        let folder = fixture.folder
        let killed = fixture.base.appending(path: "Killed")
        let isTaken = Mutex(false)
        try await fixture.backUp { fraction in
            guard fraction > 0.55,
                !isTaken.withLock({ taken in
                    defer { taken = true }
                    return taken
                })
            else { return }
            try? FileManager.default.copyItem(at: folder, to: killed)
        }
        let halves = try await LibraryBackup.list(in: killed).backups
        let half = try #require(halves.first)
        #expect(halves.count == 1 && !half.isFinished && !half.isComplete)
        #expect(half.url.lastPathComponent.hasSuffix(" (Incomplete)"), "it can be told apart in the Files app")
        let (report, copies) = try await restore(half, in: fixture)
        #expect(report.restored == 2 && report.damaged == ["C", "D"])
        #expect(Set(copies.keys) == ["A", "B"])

        // The next one clears it away.
        try files.moveItem(at: half.url, to: folder.appending(path: half.url.lastPathComponent))
        #expect(try await fixture.backups().count == 2)
        try await fixture.backUp()
        #expect(try await fixture.backups().map(\.isComplete) == [true, true])
        #expect(try fixture.names().count == 2)
    }

    @Test func cancellingLeavesNothingBehind() async throws {
        let fixture = try BackupFixture()
        for title in ["A", "B", "C"] { try await fixture.board(title, title) }
        try await fixture.backUp()
        let before = try fixture.names()
        fixture.clock.pass(BackupFixture.day)
        await #expect(throws: CancellationError.self) {
            // In a task of its own, as a test that cancels itself counts for nothing.
            _ = try await Task { [engine = fixture.engine, folder = fixture.folder, options = fixture.options] in
                try await engine.make(in: folder, options) { fraction in
                    if fraction > 0.4 { withUnsafeCurrentTask { $0?.cancel() } }
                }
            }.value
        }
        #expect(try fixture.names() == before)
    }

    @Test func boardsThatAreDamagedOrLockedAreNamedAndTheRestIsBackedUp() async throws {
        let fixture = try BackupFixture()
        let library = fixture.library
        let broken = try await fixture.board("Broken", "a")
        let secret = try await fixture.board("Diary", "b")
        let gap = try await fixture.board("Gap", "c")
        try await fixture.board("Fine", "d")
        try fixture.spoil(broken, ".json", in: fixture.base.appending(path: "Library"))
        try await library.setLocked(secret, true)
        var board = try await library.open(gap)
        let frame = Rect(x: 0, y: 0, width: 9, height: 9)
        board.items.append(Item(content: .picture(Picture(frame: frame, asset: String(repeating: "0", count: 64)))))
        try await library.save(board)

        let backup = try await fixture.backUp()
        #expect(backup.boards.map(\.title) == ["Fine", "Gap"])
        #expect(
            Set(backup.leftOut.map { "\($0.title) \($0.reason)" }) == ["Broken damaged", "Diary locked"])
        #expect(backup.missingFiles == ["Gap"], "a missing picture costs that picture")
        #expect(backup.isFinished && !backup.isComplete)
        #expect(try await fixture.backups().first?.leftOut == backup.leftOut, "it is written down too")
        let left = try files.contentsOfDirectory(atPath: backup.url.appending(path: "Boards").path)
        #expect(left.count == 4, "nothing of the others is in the folder")

        fixture.options.includesLocked = true
        let all = try await fixture.backUp()
        #expect(all.boards.map(\.title) == ["Diary", "Fine", "Gap"])
        let (_, copies) = try await restore(all, in: fixture)
        #expect(copies["Diary"]?.locked == true, "a copy of a locked board is locked")
    }

    @Test func aFolderThatCannotBeUsedIsReported() async throws {
        let fixture = try BackupFixture()
        try await fixture.board("A", "a")
        chmod(fixture.folder.path, 0o555)
        await #expect(throws: WriteError.notAllowed) { try await fixture.backUp() }
        #expect(try fixture.names().isEmpty)
        chmod(fixture.folder.path, 0o755)
        try files.removeItem(at: fixture.folder)
        await #expect(throws: WriteError.unavailable) { try await fixture.backUp() }
        await #expect(throws: WriteError.unavailable) { try await fixture.backups() }
    }

    @Test func damageToABackupCostsOnlyTheBoardItIsIn() async throws {
        let fixture = try BackupFixture()
        let id = try await fixture.board("Spoilt", "a")
        try await fixture.board("Fine", "b")
        let backup = try await fixture.backUp()
        try fixture.spoil(id, ".json", in: backup.url.appending(path: "Boards"))
        let (report, copies) = try await restore(backup, in: fixture)
        #expect(report.damaged == ["Spoilt"] && Array(copies.keys) == ["Fine"])
        #expect(await fixture.library.boards().count == 3)
    }

    @Test func aBackupOfAnotherLibraryRestoresIntoAnEmptyOne() async throws {
        let (old, new) = (try BackupFixture(), try BackupFixture())
        let id = try await old.board("Plans", "a")
        let backup = try await old.backUp()
        // Choosing the backup itself works as well as choosing the folder it is in.
        let found = try #require(try await LibraryBackup.list(in: backup.url).backups.first)
        let (report, copies) = try await restore(found, in: new)
        let copy = try #require(copies["Plans"])
        #expect(report.restored == 1)
        #expect(try await new.library.open(copy.id) == old.library.open(id).called(copy.id))
    }

    @Test func aStrangersBackupCannotReachOutsideItself() async throws {
        let fixture = try BackupFixture()
        let id = try await fixture.board("A", "a")
        let backup = try await fixture.backUp()
        let victim = fixture.base.appending(path: "victim")
        try Data("mine".utf8).write(to: victim)
        let list = backup.url.appending(path: BackupRecord.list(of: id))
        let sum = BoardStore.hash(Data("mine".utf8))
        let escape = "objects/../../../../../victim"
        try JSONEncoder().encode(BackupFiles(files: [escape: sum, "manifest.json": sum])).write(to: list)
        let (report, _) = try await restore(backup, in: fixture)
        #expect(report.damaged == ["A"])
        fixture.options.keep = 1
        try await fixture.backUp()
        #expect(files.fileExists(atPath: victim.path))
        for path in ["/etc/passwd", "../a", "objects/a/b", "versions/..", ".hidden", "other/a", "", "objects/"] {
            #expect(!PackageFiles.isSafe(path), "\(path)")
        }
    }
}
