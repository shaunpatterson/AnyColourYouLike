import Foundation
import Testing

@testable import AnyColourCore

/// What happens to boards as a whole: deleting, filing, locking.
@Suite struct SyncLibraryTests {
    @Test func deletingRestoringAndDeletingForGoodFollowToTheOtherDevice() async throws {
        let fixture = try SyncFixture()
        let (ipad, mac) = (try fixture.device("ipad"), try fixture.device("mac"))
        let id = try await ipad.newBoard("Plans", "a")
        try await fixture.settle(ipad, mac)
        try await ipad.library.delete(id)
        let date = try await ipad.info(id).deleted
        try await fixture.settle(ipad, mac)
        #expect(await mac.deletedTitles() == ["Plans"])
        for device in [ipad, mac] { #expect(try await device.info(id).deleted == date, "the thirty days start once") }

        try await mac.library.restore(id)
        try await fixture.settle(ipad, mac)
        #expect(await ipad.titles() == ["Plans"])

        try await mac.library.delete(id)
        try await mac.library.emptyRecentlyDeleted()
        try await fixture.settle(ipad, mac)
        let left = await ipad.titles() + ipad.deletedTitles()
        #expect(left.isEmpty)
        for device in [ipad, mac] {
            #expect(!FileManager.default.fileExists(atPath: device.library.packageURL(for: id).path))
            let memory = try FileManager.default.contentsOfDirectory(atPath: device.root.appending(path: "Sync").path)
            #expect(memory == ["state.json"], "nor does sync keep what was on it")
        }
        #expect(try fixture.files(ending: ".board").isEmpty)
        let late = try fixture.device("late")
        try await fixture.settle(late, mac)
        let arrived = await late.titles() + late.deletedTitles()
        #expect(arrived.isEmpty)
    }

    enum Deletion: CaseIterable { case recentlyDeleted, forGood }

    @Test(arguments: Deletion.allCases, [true, false])
    func anEditMadeWithoutKnowingOfADeletionBringsTheBoardBack(_ deletion: Deletion, deleterFirst: Bool) async throws {
        let fixture = try SyncFixture()
        let (ipad, mac) = (try fixture.device("ipad"), try fixture.device("mac"))
        let id = try await ipad.newBoard("Plans", "a")
        try await fixture.settle(ipad, mac)
        try await ipad.library.delete(id)
        if deletion == .forGood { try await ipad.library.emptyRecentlyDeleted() }
        try await mac.edit(id) { $0.reword("a", "a day's work") }
        if deleterFirst { try await fixture.settle(ipad, mac) } else { try await fixture.settle(mac, ipad) }
        for device in [ipad, mac] {
            #expect(await device.titles() == ["Plans"])
            #expect(try await device.names(id) == ["a day's work"])
        }
        // Now everybody knows of the edit, so deleting works.
        try await mac.library.delete(id)
        try await fixture.settle(mac, ipad)
        #expect(await ipad.deletedTitles() == ["Plans"])
    }

    @Test func foldersFavoritesAndTagsFollow() async throws {
        let fixture = try SyncFixture()
        let (ipad, mac) = (try fixture.device("ipad"), try fixture.device("mac"))
        let id = try await ipad.newBoard("Plans", "a")
        let work = try await ipad.library.createFolder(name: "Work")
        let inner = try await ipad.library.createFolder(name: "Inner", parent: work.id)
        try await ipad.library.move(id, to: inner.id)
        try await fixture.settle(ipad, mac)
        #expect(await mac.library.folders == [work, inner])
        #expect(try await mac.info(id).folder == inner.id)

        // Different things about one board, changed apart.
        try await ipad.library.setFavorite(id, true)
        try await mac.library.setTags(id, ["blue"])
        try await mac.library.renameFolder(work.id, to: "Office")
        try await fixture.settle(ipad, mac)
        for device in [ipad, mac] {
            let info = try await device.info(id)
            #expect((info.favorite, info.tags, info.folder) == (true, ["blue"], inner.id))
            #expect(await device.library.folders.map(\.name) == ["Office", "Inner"])
        }

        // Moved into a folder that somebody else was deleting.
        let other = try await mac.newBoard("Late", "b")
        try await fixture.settle(ipad, mac)
        try await ipad.library.deleteFolder(work.id)
        try await mac.library.move(other, to: work.id)
        try await fixture.settle(ipad, mac)
        for device in [ipad, mac] {
            #expect(await device.library.folders.map(\.parent) == [nil])
            #expect(try await device.info(other).folder == nil)
            #expect(try await device.info(id).folder == inner.id)
        }
    }

    @Test func aLockedBoardNeverEntersTheFolder() async throws {
        let fixture = try SyncFixture()
        let (ipad, mac) = (try fixture.device("ipad"), try fixture.device("mac"))
        let secret = try await ipad.newBoard("Secret", "a")
        try await ipad.library.setTags(secret, ["private"])
        try await ipad.library.setLocked(secret, true)
        try await fixture.settle(ipad, mac)
        #expect(try fixture.files(ending: ".board").isEmpty)
        #expect(await mac.titles().isEmpty)
        for file in try fixture.files(ending: "index") {
            let json = try SyncFile.unpack(Data(try Data(contentsOf: file).dropFirst(BoardStore.hashLength)))
            #expect(String(bytes: json, encoding: .utf8)?.contains("private") == false)
        }

        try await ipad.library.setLocked(secret, false)
        try await fixture.settle(ipad, mac)
        #expect(await mac.titles() == ["Secret"])
        #expect(try await mac.info(secret).tags == ["private"])
    }

    @Test func lockingTakesABoardOutOfTheFolderAndLocksItEverywhere() async throws {
        let fixture = try SyncFixture()
        let (ipad, mac) = (try fixture.device("ipad"), try fixture.device("mac"))
        let id = try await ipad.newBoard("Diary", "a")
        let asset = try await ipad.library.store(for: id).addAsset(Data("photo".utf8))
        try await ipad.edit(id) { $0.items.append(syncedFile(asset)) }
        try await fixture.settle(ipad, mac)
        #expect(try fixture.files(ending: ".bin").count == 1)
        try await mac.library.setLocked(id, true)
        try await mac.sync()
        try await ipad.sync()
        #expect(try await ipad.info(id).locked == true, "as soon as it hears of it")
        try await fixture.settle(mac, ipad)
        let left = try fixture.files(ending: ".board") + fixture.files(ending: ".bin")
        #expect(left.isEmpty)

        // Unlocking takes the owner, on each device. Until then what is there waits.
        try await ipad.edit(id) { $0.reword("a", "still locked") }
        try await mac.library.setLocked(id, false)
        try await fixture.settle(mac, ipad)
        #expect(try await ipad.info(id).locked == true)
        #expect(try await mac.info(id).locked == nil)
        #expect(try await mac.names(id) == ["a", "f"])
        try await ipad.library.setLocked(id, false)
        try await fixture.settle(mac, ipad)
        #expect(try await mac.names(id) == ["f", "still locked"])
        #expect(try await mac.info(id).locked == nil)
    }

    /// A lock must hold on a device that gets the board from somebody who has yet to hear of it.
    @Test func aBoardLockedAnywhereArrivesLocked() async throws {
        let fixture = try SyncFixture()
        let ((_, mac), id) = try await fixture.pair()
        try await mac.library.setLocked(id, true)
        try await mac.sync()
        let late = try fixture.device("late")
        try await late.sync()
        #expect(try await late.info(id).locked == true)
    }

    @Test func aBoardArrivesWithItsOwnDateAndCanBeMarkedAndUnmarked() async throws {
        let fixture = try SyncFixture()
        let ((ipad, mac), id) = try await fixture.pair()
        let (here, there) = (try await ipad.info(id), try await mac.info(id))
        #expect(!there.favorite && there.modified == here.modified && there.locked == nil)
        for favorite in [true, false, true, false] {
            try await ipad.library.setFavorite(id, favorite)
            try await fixture.settle(ipad, mac)
            #expect(try await mac.info(id).favorite == favorite)
        }
    }

    @Test func aFolderCannotContainItself() {
        let (a, b) = (UUID(), UUID())
        var index = Library.Index()
        index.folders = [Folder(id: a, name: "a", parent: b), Folder(id: b, name: "b", parent: a)]
        var catalog = SyncCatalog()
        catalog.record(index, locks: [:], gone: [], by: UUID())
        _ = catalog.apply(to: &index, after: catalog, held: [])
        let parents = Dictionary(uniqueKeysWithValues: index.folders.map { ($0.id, $0.parent) })
        for folder in index.folders {
            var (next, steps) = (folder.parent, 0)
            while let id = next, steps < 3 { (next, steps) = (parents[id].flatMap(\.self), steps + 1) }
            #expect(next == nil)
        }
    }

    @Test func losingTheListOfBoardsDeletesNothing() async throws {
        let fixture = try SyncFixture()
        let (ipad, mac) = (try fixture.device("ipad"), try fixture.device("mac"))
        let id = try await ipad.newBoard("Plans", "a")
        try await fixture.settle(ipad, mac)
        try FileManager.default.removeItem(at: ipad.root.appending(path: "library.json"))
        let again = try ipad.relaunched()
        #expect(await again.titles().isEmpty)
        try await fixture.settle(again, mac)
        #expect(await again.titles() == ["Plans"])
        #expect(await mac.titles() == ["Plans"])
        #expect(try await again.names(id) == ["a"])
    }
}

func syncedFile(_ asset: String) -> Item {
    Item(content: .file(FileCard(frame: Rect(x: 0, y: 0, width: 9, height: 9), asset: asset, name: "f")))
}
