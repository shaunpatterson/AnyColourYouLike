import AnyColourCanvas
import AnyColourCore
import CoreGraphics
import Foundation
import Testing

#if canImport(AppKit)
    import AppKit
#endif

@testable import AnyColourUI

/// A folder two apps can both reach.
@MainActor
private final class Desk {
    let base = FileManager.default.temporaryDirectory.appending(path: "sync-app-\(UUID().uuidString)")
    var folder: URL { base.appending(path: "Shared") }

    init() throws { try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true) }

    deinit { try? FileManager.default.removeItem(at: base) }

    func app(_ name: String) throws -> AppModel { try AppModel(root: base.appending(path: name)) }

    /// Two apps that sync with the folder and have the same board open.
    func pair() async throws -> (ipad: AppModel, mac: AppModel) {
        let (ipad, mac) = (try app("ipad"), try app("mac"))
        await ipad.newBoard()
        ipad.editor?.rename("Plans")
        ipad.editor?.insert(box(0))
        await ipad.syncing.choose(folder)
        await mac.syncing.choose(folder)
        await mac.open(try #require(mac.boards.first).id)
        return (ipad, mac)
    }
}

private func box(_ x: Double) -> Item.Content {
    .shape(Shape(kind: .rectangle, frame: Rect(x: x, y: 0, width: 60, height: 60)))
}

@MainActor @Suite(.oneWindow)
struct SyncAppTests {
    @Test func theBoardOnScreenTakesInChangesAndUndoLeavesThemAlone() async throws {
        let desk = try Desk()
        let (ipad, mac) = try await desk.pair()
        #expect(mac.editor?.board == ipad.editor?.board)
        let picture = try Exporter.png(Board(title: "p", items: [Item(content: box(0))]), images: [:], longestSide: 40)
        await ipad.insertFile(picture)
        ipad.editor?.insert(box(100))
        mac.editor?.insert(box(200))

        await ipad.syncing.syncNow()
        await mac.syncing.syncNow()
        await ipad.syncing.syncNow()
        #expect(mac.editor?.board.items.count == 4)
        #expect(mac.editor?.board == ipad.editor?.board)
        #expect(Set(mac.images.keys) == Set(ipad.images.keys) && mac.images.count == 1)
        #expect(mac.error == nil && ipad.error == nil)

        mac.editor?.undo()
        await mac.syncing.syncNow()
        await ipad.syncing.syncNow()
        #expect(ipad.editor?.board.items.count == 3, "only the box the Mac added is gone")
        #expect(mac.editor?.board == ipad.editor?.board)

        let id = try #require(mac.editor?.board.id)
        let board = mac.editor?.board
        await mac.close()
        #expect(try await mac.library.open(id) == board)
        // Closed again, the board is changed on disk.
        ipad.editor?.insert(box(300))
        await ipad.syncing.syncNow()
        await mac.syncing.syncNow()
        #expect(try await mac.library.open(id).items.count == 4)
    }

    @Test func theFolderIsRememberedUntilSyncingStops() async throws {
        let desk = try Desk()
        let (ipad, _) = try await desk.pair()
        let date = try #require(ipad.syncing.lastSync)
        #expect(ipad.syncing.status.hasPrefix("Last Synced"))
        let relaunched = try desk.app("ipad")
        #expect(relaunched.syncing.folderName == "Shared")
        #expect(relaunched.syncing.lastSync == date)
        relaunched.syncing.stop()
        #expect(relaunched.syncing.status == "Off")
        #expect(try desk.app("ipad").syncing.folderName == nil)
        await relaunched.refresh()
        #expect(relaunched.boards.map(\.title) == ["Plans"], "the boards stay")
    }

    @Test func aMissingFolderIsExplainedAndForgottenOnceItIsBack() async throws {
        let desk = try Desk()
        let (ipad, _) = try await desk.pair()
        let away = desk.base.appending(path: "away")
        let files = FileManager.default
        // Deleted, not moved: a bookmark follows a folder that is renamed.
        try files.copyItem(at: desk.folder, to: away)
        try files.removeItem(at: desk.folder)
        ipad.editor?.insert(box(100))
        await ipad.syncing.syncNow()
        #expect(ipad.syncing.problem == SyncError.folderUnavailable.errorDescription)
        #expect(ipad.syncing.status == "Could Not Sync")
        #expect(ipad.error == nil, "syncing by itself does not interrupt")
        #expect(ipad.editor?.board.items.count == 2)
        try files.moveItem(at: away, to: desk.folder)
        await ipad.syncing.choose(desk.folder)
        #expect(ipad.syncing.problem == nil)
    }

    @Test func changesAreSyncedAShortWhileAfterTheyAreSaved() async throws {
        let desk = try Desk()
        let (ipad, _) = try await desk.pair()
        await ipad.syncing.syncNow()
        #expect(!ipad.syncing.isScheduled)
        ipad.editor?.insert(box(100))
        await ipad.flush()
        #expect(ipad.syncing.isScheduled)
        await ipad.syncing.syncNow()
        #expect(!ipad.syncing.isScheduled)
        await ipad.createFolder(named: "Work")
        #expect(ipad.syncing.isScheduled)
        ipad.syncing.stop()
        await ipad.createFolder(named: "Home")
        #expect(!ipad.syncing.isScheduled)
    }

    @Test func aBoardDeletedElsewhereDoesNotStayOpen() async throws {
        let desk = try Desk()
        let (ipad, mac) = try await desk.pair()
        let id = try #require(ipad.editor?.board.id)
        await ipad.delete(id)
        await ipad.deletePermanently(id)
        await ipad.syncing.syncNow()
        await mac.syncing.syncNow()
        #expect(mac.editor == nil)
        #expect(mac.error?.contains("Plans") == true)
        await mac.syncing.syncNow()
        #expect(await mac.library.boards(deleted: true).isEmpty)
    }

    @Test func filesStillOnTheirWayAreLookedForAgain() async throws {
        let desk = try Desk()
        let (ipad, mac) = try await desk.pair()
        // The Mac also syncs by itself, and on a slow machine it would do so before the files are gone.
        try await mac.syncing.paused {
            ipad.editor?.insert(box(100))
            await ipad.syncing.syncNow()
            let files = FileManager.default
            let all = try files.subpathsOfDirectory(atPath: desk.folder.path)
            for path in all where path.hasSuffix(".board") {
                try files.removeItem(at: desk.folder.appending(path: path))
            }
        }
        .get()
        await mac.syncing.syncNow()
        #expect(mac.syncing.status == "Waiting for 1 File")
        #expect(mac.syncing.isScheduled)
        #expect(mac.editor?.board.items.count == 1)
    }

    #if canImport(AppKit)
        @Test func theSyncSettingsOpenOverTheWindow() async throws {
            let harness = try Harness(root: temporaryRoot())
            harness.model.syncing.isShowingSettings = true
            try await harness.until("the sheet is up") { harness.window.attachedSheet != nil }
            harness.model.syncing.isShowingSettings = false
            try await harness.until("the sheet is gone") { harness.window.attachedSheet == nil }
            await harness.close()
        }
    #endif
}
