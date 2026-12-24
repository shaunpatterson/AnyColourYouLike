import AnyColourCanvas
import AnyColourCore
import Foundation
import Testing

@testable import AnyColourUI

/// An app, and a folder for its backups.
@MainActor
private final class Desk {
    let base = FileManager.default.temporaryDirectory.appending(path: "archive-\(UUID().uuidString)")
    var folder: URL { base.appending(path: "Backups") }
    let model: AppModel
    var archive: ArchiveSession { model.archive }

    init() async throws {
        model = try AppModel(root: base.appending(path: "App"))
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try await board("Plans")
    }

    deinit { try? FileManager.default.removeItem(at: base) }

    /// Makes a board with one box, and closes it.
    func board(_ title: String) async throws {
        await model.newBoard()
        model.editor?.rename(title)
        try await touch()
    }

    /// Changes the open board, or the first, and closes it.
    func touch() async throws {
        if model.editor == nil { await model.open(try #require(model.boards.first).id) }
        model.editor?.insert(.shape(Shape(kind: .rectangle, frame: Rect(x: 0, y: 0, width: 60, height: 60))))
        await model.close()
        await archive.daily?.value
    }

    func backups() async throws -> [Backup] { try await LibraryBackup.list(in: folder).backups }
}

@MainActor
struct ArchiveTests {
    @Test func theDailyBackupIsMadeOnceADayWhenABoardCloses() async throws {
        let desk = try await Desk()
        desk.archive.choose(desk.folder)
        try await desk.touch()
        #expect(try await desk.backups().isEmpty, "not before it is asked for")
        desk.archive.change { $0.isDaily = true }
        try await desk.touch()
        #expect(try await desk.backups().map(\.isComplete) == [true])
        try await desk.touch()
        #expect(try await desk.backups().count == 1, "the day has its backup")
        #expect(desk.model.work.notice == nil && desk.archive.work.notice == nil, "nobody is interrupted")

        let relaunched = try AppModel(root: desk.base.appending(path: "App"))
        #expect(relaunched.archive.settings == desk.archive.settings)
        desk.archive.now = { Date(timeIntervalSinceNow: 86_400) }
        try await desk.touch()
        #expect(try await desk.backups().count == 2)
    }

    @Test func aFailingDailyBackupIsSaidOnceAndTriedAgain() async throws {
        let desk = try await Desk()
        desk.archive.choose(desk.folder)
        desk.archive.change { $0.isDaily = true }
        try FileManager.default.removeItem(at: desk.folder)
        try await desk.touch()
        #expect(desk.model.error?.contains("could not be backed up") == true)
        #expect(desk.archive.problem == WriteError.unavailable.errorDescription)
        desk.model.error = nil
        try await desk.touch()
        #expect(desk.model.error == nil && desk.archive.problem != nil)

        try FileManager.default.createDirectory(at: desk.folder, withIntermediateDirectories: true)
        desk.archive.choose(desk.folder)
        try await desk.touch()
        #expect(desk.archive.problem == nil)
        #expect(try await desk.backups().count == 1)
    }

    @Test func lockedBoardsAreNamedAndOnlyTheOwnerCanIncludeThem() async throws {
        let desk = try await Desk()
        desk.model.authenticate = { _ in true }
        try await desk.model.library.setLocked(try #require(desk.model.boards.first).id, true)
        desk.archive.choose(desk.folder)
        await desk.archive.backUp()
        #expect(desk.archive.remarks == ["“Plans” is locked, so it was left out."])
        #expect(desk.archive.work.notice?.message.contains("Plans") == true)

        desk.model.authenticate = { _ in false }
        await desk.archive.includeLocked(true)
        #expect(!desk.archive.settings.includesLocked)
        desk.model.authenticate = { _ in true }
        await desk.archive.includeLocked(true)
        await desk.archive.backUp()
        #expect(desk.archive.remarks.isEmpty)
        #expect(try await desk.backups().map(\.boards.count).sorted() == [0, 1])
    }

    @Test func restoringAddsCopiesAndSaysWhere() async throws {
        let desk = try await Desk()
        desk.archive.choose(desk.folder)
        await desk.archive.backUp()
        let original = try #require(desk.model.boards.first)
        await desk.archive.browse()
        let backup = try #require(desk.archive.found?.backups.first)
        await desk.archive.restore(backup, boards: Set(backup.boards.map(\.id)), withShapes: false)
        #expect(desk.model.boards.map(\.title) == ["Plans", "Plans"])
        #expect(desk.model.boards.contains(original))
        let folder = try #require(desk.model.folders.first)
        #expect(desk.archive.work.notice?.title == "1 Board Restored")
        #expect(desk.archive.work.notice?.message.contains(folder.name) == true)
        #expect(desk.model.error == nil)
    }

    @Test func exportingEverythingNamesWhatIsNotInIt() async throws {
        let desk = try await Desk()
        try await desk.board("Diary")
        desk.model.authenticate = { _ in true }
        try await desk.model.library.setLocked(try #require(desk.model.boards.first { $0.title == "Diary" }).id, true)
        await desk.archive.exportAll(to: desk.folder)
        let notice = try #require(desk.archive.work.notice)
        #expect(notice.title == "1 Board Exported" && notice.message.contains("“Diary” is locked"))
        let made = try #require(try FileManager.default.contentsOfDirectory(atPath: desk.folder.path).first)
        #expect(notice.message.contains(made))
        let names = try FileManager.default.contentsOfDirectory(atPath: desk.folder.appending(path: made).path)
        #expect(names.sorted() == ["Plans.anycolour", "Plans.pdf"])
    }

    @Test func aBoardWithAMissingPictureOpensAndExportsWithoutIt() async throws {
        let desk = try await Desk()
        let id = try #require(desk.model.boards.first).id
        var board = try await desk.model.library.open(id)
        let frame = Rect(x: 100, y: 0, width: 50, height: 50)
        board.items.append(Item(content: .picture(Picture(frame: frame, asset: String(repeating: "0", count: 64)))))
        try await desk.model.library.save(board)
        await desk.model.open(id)
        #expect(desk.model.editor?.board.items.count == 2 && desk.model.error == nil)
        for format in [ExportFormat.pdf, .png, .svg] {
            let made = try #require(await desk.model.export(format, of: .board))
            #expect(made.notes == [ExportNote.missingPictures(1).words])
            #expect(made.url.lastPathComponent.hasPrefix("Plans."))
            made.discard()
        }
    }

    @Test func noReadableFileOfALockedBoardStaysBehind() async throws {
        let desk = try await Desk()
        desk.model.authenticate = { _ in true }
        let id = try #require(desk.model.boards.first).id
        try await desk.model.library.setLocked(id, true)
        try await desk.model.library.noteEncryptionOffered(id)
        await desk.model.open(id)
        let made = try #require(await desk.model.export(.pdf, of: .board))
        #expect(FileManager.default.fileExists(atPath: made.url.path))
        await desk.model.close()
        #expect(!FileManager.default.fileExists(atPath: made.url.path))
    }

    @Test func aPictureOfAVeryLargeBoardSaysHowMuchSmallerItIs() async throws {
        let desk = try await Desk()
        let old = desk.model.scratch.folder.appending(path: "exports/yesterday")
        try FileManager.default.createDirectory(at: old, withIntermediateDirectories: true)
        let yesterday = Date(timeIntervalSinceNow: -86_400)
        try FileManager.default.setAttributes([.creationDate: yesterday], ofItemAtPath: old.path)

        await desk.model.open(try #require(desk.model.boards.first).id)
        desk.model.editor?.insert(
            .shape(Shape(kind: .rectangle, frame: Rect(x: 16_276, y: 0, width: 60, height: 60))))
        let made = try #require(await desk.model.export(.png, of: .board))
        defer { made.discard() }
        #expect(made.notes.count == 1 && made.notes.first?.contains("50") == true)
        #expect(!FileManager.default.fileExists(atPath: old.path), "nobody is still saving yesterday's file")
        let words = [ExportNote.missingPictures(2), .coarseInk(0.5), .missingInk, .notDrawn].map(\.words)
        #expect(Set(words).count == 4 && words.first?.contains("2 pictures") == true)
    }
}

@MainActor
struct LongTaskTests {
    @Test func oneThingAtATimeWhichCanBeStopped() async throws {
        let task = LongTask()
        let (started, begin) = AsyncStream.makeStream(of: Void.self)
        let (never, end) = AsyncStream.makeStream(of: Void.self)
        defer { end.finish() }
        let first = Task {
            try await task.run("First", isQuiet: false) { progress in
                progress(0.5)
                begin.yield()
                // Nothing ever comes, so only being stopped ends this.
                for await _ in never {}
                try Task.checkCancellation()
            }
        }
        for await _ in started { break }
        #expect(task.title == "First")
        await #expect(throws: LongTask.Busy.self) { try await task.run("Second", isQuiet: false) { _ in } }
        #expect(task.title == "First")
        task.cancel()
        await #expect(throws: CancellationError.self) { try await first.value }
        #expect(!task.isRunning && !task.isShown)
        #expect(try await task.run("Third", isQuiet: false) { _ in 3 } == 3)
    }

    enum End: CaseIterable { case finished, failed, stopped }

    /// The time before it is shown may be over just as the work ends.
    @Test(arguments: End.allCases) func whatIsOverIsNotShownAfterAll(_ end: End) async {
        let task = LongTask()
        let (over, endWait) = AsyncStream.makeStream(of: Void.self)
        let (wentOn, goOn) = AsyncStream.makeStream(of: Void.self)
        let (waiting, beginWait) = AsyncStream.makeStream(of: Void.self)
        task.wait = {
            beginWait.yield()
            // A task of its own does not hear that the work has ended, like a wait that was over before.
            await Task { for await _ in over { break } }.value
            goOn.yield()
        }
        let work = Task {
            try await task.run("Work", isQuiet: false) { _ in
                for await _ in waiting { break }
                switch end {
                case .finished: return
                case .failed: throw LongTask.Busy()
                case .stopped:
                    await task.cancel()
                    try Task.checkCancellation()
                }
            }
        }
        _ = await work.result
        #expect(!task.isRunning && !task.isShown)
        endWait.yield()
        for await _ in wentOn { break }
        #expect(!task.isShown)
    }
}

#if canImport(AppKit)
    import AppKit

    @MainActor @Suite(.oneWindow)
    struct ArchiveWindowTests {
        @Test func theSheetsOpenOverTheWindow() async throws {
            let root = temporaryRoot()
            defer { try? FileManager.default.removeItem(at: root) }
            let harness = try Harness(root: root)
            for panel in [ArchiveSession.Panel.backup, .restore] {
                harness.model.archive.panel = panel
                try await harness.until("the sheet is up") { harness.window.attachedSheet != nil }
                harness.model.archive.panel = nil
                try await harness.until("the sheet is gone") { harness.window.attachedSheet == nil }
            }
            harness.model.work.note(["Something to know."])
            try await harness.until("the alert is up") { harness.window.attachedSheet != nil }
            await harness.close()
        }
    }
#endif
