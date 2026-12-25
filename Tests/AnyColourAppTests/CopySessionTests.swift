import AnyColourCore
import Foundation
import Testing

@testable import AnyColourUI

private let day: TimeInterval = 86_400

/// An app with a few boards, and folders for its copies.
@MainActor
private final class Desk {
    let base = FileManager.default.temporaryDirectory.appending(path: "copies-\(UUID().uuidString)")
    private(set) var model: AppModel
    var copies: CopySession { model.copies }
    var line: CopyLine { copies.facts.line(at: copies.time) }

    init(boards: Int) async throws {
        model = try AppModel(root: base.appending(path: "App"))
        for number in 0..<boards { try await model.library.create(title: "Board \(number)") }
        await model.refresh()
    }

    deinit { try? FileManager.default.removeItem(at: base) }

    func folder(_ name: String) throws -> URL {
        let url = base.appending(path: name)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    func relaunch() async throws {
        model = try AppModel(root: base.appending(path: "App"))
        await model.refresh()
    }

    /// Moves the app's clock, but not the one that dates files.
    func move(days: Double) async {
        copies.clock.now = { Date(timeIntervalSinceNow: days * day) }
        model.archive.now = copies.clock.now
        await model.refresh()
    }

    func spoil(_ id: UUID) throws {
        try Data("spoilt".utf8).write(to: model.library.packageURL(for: id).appending(path: "manifest.json"))
    }
}

@MainActor
struct CopySessionTests {
    @Test func theSuggestionComesTwiceAndNeverAgain() async throws {
        let desk = try await Desk(boards: 2)
        #expect(!desk.copies.isSuggesting)
        #expect(desk.line.tone == .onlyHere && desk.line.words == "Only on this \(CopySession.device)")
        try await desk.model.library.create(title: "Third")
        await desk.model.refresh()
        #expect(desk.copies.isSuggesting)
        for _ in 0..<2 {
            desk.copies.notNow()
            #expect(!desk.copies.isSuggesting)
            try await desk.relaunch()
            #expect(!desk.copies.isSuggesting)
            // Refused in the first round, and for good in the second.
            await desk.move(days: 31)
        }
        #expect(!desk.copies.isSuggesting)
        await desk.move(days: 4_000)
        #expect(!desk.copies.isSuggesting)
    }

    @Test func choosingAFolderKeepsACopyFromThenOn() async throws {
        let desk = try await Desk(boards: 3)
        let folder = try desk.folder("Copies")
        await desk.model.archive.keepCopies(in: folder)
        #expect(!desk.copies.isSuggesting)
        #expect(desk.model.archive.settings.isDaily)
        #expect(desk.model.archive.work.notice?.title == "Backup Finished")
        #expect(desk.line.tone == .fine && desk.line.words.hasPrefix("Backed up "))
        #expect(try await LibraryBackup.list(in: folder).backups.count == 1)

        // Allowing the same folder again does not forget what is in it, and another folder is another matter.
        desk.model.archive.choose(folder)
        #expect(desk.line.tone == .fine)
        desk.model.archive.choose(try desk.folder("Other"))
        #expect(desk.line.tone == .onlyHere)
    }

    @Test func whyThereIsNoBackupIsStillSaidAfterARelaunch() async throws {
        let desk = try await Desk(boards: 1)
        let folder = try desk.folder("Copies")
        await desk.model.archive.keepCopies(in: folder)
        try FileManager.default.removeItem(at: folder)
        await desk.model.archive.backUp()
        #expect(desk.model.error != nil)
        try await desk.relaunch()
        await desk.move(days: 9)
        #expect(desk.line.tone == .trouble)
        #expect(desk.line.words == "No backup for 9 days: the folder cannot be opened")
        await desk.model.archive.keepCopies(in: try desk.folder("Copies"))
        #expect(desk.line.tone == .fine)
    }

    @Test func aBackupWithoutADamagedBoardIsNotTheLastBackup() async throws {
        let desk = try await Desk(boards: 3)
        let folder = try desk.folder("Copies")
        let whole = try #require(desk.model.boards.first).id
        try desk.spoil(try #require(desk.model.boards.last).id)
        await desk.model.archive.keepCopies(in: folder)
        #expect(desk.line.tone == .trouble && desk.line.words == "No backup yet: 1 board is damaged")
        // The day has had its backup all the same, or there would be one for every board that is closed.
        await desk.model.open(whole)
        await desk.model.close()
        #expect(desk.model.archive.daily == nil)
        try await desk.relaunch()
        await desk.model.open(whole)
        await desk.model.close()
        #expect(desk.model.archive.daily == nil)
        #expect(try await LibraryBackup.list(in: folder).backups.count == 1)
    }

    @Test func aLockedBoardIsCountedAsOnlyHere() async throws {
        let desk = try await Desk(boards: 3)
        try await desk.model.library.setLocked(try #require(desk.model.boards.first).id, true)
        await desk.model.refresh()
        await desk.model.archive.keepCopies(in: try desk.folder("Copies"))
        await desk.model.syncing.choose(try desk.folder("Shared"))
        #expect(desk.line.detail == "2 of 3; 1 locked board is only on this \(CopySession.device)")
        desk.model.authenticate = { _ in true }
        await desk.model.archive.includeLocked(true)
        await desk.model.archive.backUp()
        #expect(desk.line.detail != "2 of 3; 1 locked board is only on this \(CopySession.device)")
        #expect(desk.copies.facts.backup.flatMap(desk.copies.facts.leftOut) == nil)
        #expect(desk.copies.facts.sync.flatMap(desk.copies.facts.leftOut)?.hasPrefix("2 of 3") == true)
    }

    /// Written before these things were remembered, and by somebody who means harm.
    @Test func whatIsNotKnownOfAFolderDoesNotStopItsUse() async throws {
        let desk = try await Desk(boards: 1)
        await desk.model.archive.keepCopies(in: try desk.folder("Copies"))
        let file = desk.base.appending(path: "App/Backup/settings.json")
        var saved = try #require(try JSONSerialization.jsonObject(with: Data(contentsOf: file)) as? [String: Any])
        var folder = try #require(saved["folder"] as? [String: Any])
        for key in ["path", "place", "boards"] { folder[key] = nil }
        saved["folder"] = folder
        try JSONSerialization.data(withJSONObject: saved).write(to: file)
        try await desk.relaunch()
        #expect(desk.line.tone == .fine && desk.line.detail == nil)

        for key in ["path", "place", "boards", "trouble", "lastSync"] { folder[key] = ["nonsense": -1] }
        saved["folder"] = folder
        try JSONSerialization.data(withJSONObject: saved).write(to: file)
        try await desk.relaunch()
        #expect(desk.line.tone == .onlyHere && desk.model.archive.settings.folder?.name == "Copies")
        await desk.model.archive.backUp()
        #expect(desk.line.tone == .fine)
    }

    @Test func thePageLeadsToTheSettingsOnceItHasGone() async throws {
        let desk = try await Desk(boards: 1)
        desk.copies.pageClosed()
        #expect(desk.model.archive.panel == nil && !desk.model.syncing.isShowingSettings)
        desk.copies.next = .backup
        desk.copies.pageClosed()
        #expect(desk.model.archive.panel == .backup)
        desk.copies.next = .sync
        desk.copies.pageClosed()
        #expect(desk.model.syncing.isShowingSettings && desk.copies.next == nil)
    }
}

@MainActor
struct SyncOfferTests {
    @Test func aFolderWithBoardsIsOnlySyncedWithOnceItIsAgreedTo() async throws {
        let (here, there) = (try await Desk(boards: 1), try await Desk(boards: 3))
        let (syncing, folder) = (here.model.syncing, try here.folder("Shared"))
        await there.model.syncing.consider(folder)
        #expect(there.model.syncing.folderName == "Shared", "there was nothing in it to ask about")

        await syncing.consider(folder)
        let offer = try #require(syncing.offer)
        #expect(offer.survey == SyncSurvey(boards: 3) && syncing.folderName == nil && !syncing.isLooking)
        #expect(here.copies.facts.words(for: offer.survey).contains("They will be added to your 1."))
        syncing.decline()
        await syncing.accept()
        #expect(syncing.folderName == nil && here.model.boards.count == 1)

        await syncing.consider(folder)
        await syncing.accept()
        #expect(here.model.boards.count == 4)
        #expect(syncing.inFolder == 4 && syncing.offer == nil)
        #expect(here.line.words == "In sync with Shared, just now")
    }

    @Test func stoppingSaysThatTheBoardsAreStillHereAndStartingAgainKeepsThem() async throws {
        let (here, there) = (try await Desk(boards: 2), try await Desk(boards: 1))
        let folder = try here.folder("Shared")
        await there.model.syncing.choose(folder)
        await here.model.syncing.choose(folder)
        #expect(here.model.boards.count == 3)
        here.model.syncing.stopFromMenu()
        #expect(here.model.syncing.hasStopped)
        #expect(
            here.model.archive.work.notice?.message == "Your 3 boards are still on this \(CopySession.device).")

        // The other device deletes all of them meanwhile.
        await there.model.syncing.syncNow()
        #expect(there.model.boards.count == 3)
        for board in there.model.boards { await there.model.deletePermanently(board.id) }
        await there.model.syncing.syncNow()
        await here.model.syncing.choose(folder)
        #expect(here.model.boards.count == 3 && !here.model.syncing.hasStopped)
    }

    @Test func aFolderThatIsGoneIsExplainedBeforeAndAfter() async throws {
        let desk = try await Desk(boards: 1)
        await desk.model.syncing.consider(desk.base.appending(path: "Nowhere"))
        #expect(desk.model.syncing.problem?.contains("cannot be used") == true && !desk.model.syncing.isLooking)
        let folder = try desk.folder("Shared")
        await desk.model.syncing.choose(folder)
        try FileManager.default.removeItem(at: folder)
        await desk.model.syncing.syncNow()
        #expect(desk.line.tone == .trouble && desk.line.words.hasPrefix("Not in sync since "))
        #expect(desk.line.words.hasSuffix(": the folder cannot be opened"))
    }
}

#if canImport(AppKit)
    import AppKit

    @MainActor @Suite(.oneWindow)
    struct WhereBoardsWindowTests {
        @Test func thePageOpensAndLeadsOn() async throws {
            let root = temporaryRoot()
            defer { try? FileManager.default.removeItem(at: root) }
            let harness = try Harness(root: root)
            harness.model.copies.isShown = true
            try await harness.until("the page is up") { harness.window.attachedSheet != nil }
            harness.model.copies.isShown = false
            try await harness.until("the page is gone") { harness.window.attachedSheet == nil }
            harness.model.copies.showReadable()
            try await harness.until("the page is up again") { harness.window.attachedSheet != nil }
            harness.model.copies.next = .backup
            harness.model.copies.isShown = false
            try await harness.until("the settings follow") { harness.model.archive.panel == .backup }
            harness.model.archive.panel = nil
            try await harness.until("the sheet is gone") { harness.window.attachedSheet == nil }
            await harness.close()
        }
    }
#endif
