import Foundation
import Testing

@testable import AnyColourCore

private let password = VaultFixture.password

extension SyncDevice {
    /// As the app does it.
    func encrypt(_ id: UUID) async throws {
        _ = try await library.encrypt(id, password: password, replica: await engine.replica(of: id))
        try await engine.forgetContents(of: id)
    }

    func decrypt(_ id: UUID) async throws {
        if let replica = try await library.replica(of: id) { try await engine.restore(replica: replica, of: id) }
        try await library.decrypt(id)
    }
}

/// What sync keeps on this device and in the folder.
@Suite struct VaultSyncTests {
    @Test func syncKeepsNothingReadableOfAnEncryptedBoard() async throws {
        let fixture = try SyncFixture()
        let (ipad, mac) = (try fixture.device("ipad"), try fixture.device("mac"))
        let id = try await ipad.newBoard("Diary", "salary-note")
        let asset = try await ipad.library.store(for: id).addAsset(Data("picture-bytes".utf8))
        try await ipad.edit(id) { $0.items.append(syncedFile(asset)) }
        try await ipad.library.setTags(id, ["tag-word"])
        try await fixture.settle(ipad, mac)

        try await ipad.encrypt(id)
        #expect(await ipad.engine.replica(of: id) == nil)
        #expect(try leaks(in: ipad.root).isEmpty)
        // Unlocked or not, further syncs leave the board alone and quietly so.
        try await ipad.edit(id) { $0.reword("salary-note", "older-note") }
        try await fixture.settle(ipad, mac)
        #expect(try await ipad.sync().problems.isEmpty)
        #expect(await ipad.engine.replica(of: id) == nil)
        #expect(try leaks(in: ipad.root).isEmpty, "not even tags that another device still had in the folder")
        #expect(try fixture.files(ending: ".board").isEmpty && fixture.files(ending: ".bin").isEmpty)
        let memory = try String(contentsOf: ipad.root.appending(path: "Sync/state.json"), encoding: .utf8)
        #expect(!memory.contains(asset), "whoever has the same picture would recognise its name")
        let there = try await mac.info(id)
        #expect(there.locked == true && there.encrypted == nil)
        #expect(try await mac.names(id) == ["f", "salary-note"])
    }

    @Test func syncGoesOnWhereItLeftOffOnceTheLockIsRemoved() async throws {
        let fixture = try SyncFixture()
        let (ipad, mac) = (try fixture.device("ipad"), try fixture.device("mac"))
        let id = try await ipad.newBoard("Plans", "a", "b", "c")
        try await ipad.library.setTags(id, ["blue"])
        try await fixture.settle(ipad, mac)
        try await ipad.encrypt(id)
        try await ipad.edit(id) {
            $0.remove("a")
            $0.reword("b", "b on the iPad")
        }
        try await fixture.settle(ipad, mac)
        try await mac.library.setLocked(id, false)
        try await mac.edit(id) { $0.reword("c", "c on the Mac") }
        try await fixture.settle(mac, ipad)
        #expect(try await ipad.names(id) == ["b on the iPad", "c"])

        try await ipad.decrypt(id)
        try await fixture.settle(ipad, mac)
        for device in [ipad, mac] {
            #expect(try await device.names(id) == ["b on the iPad", "c on the Mac"], "what was deleted stays so")
            #expect(try await device.info(id).tags == ["blue"])
            #expect(try await device.conflicts(id).isEmpty)
        }
    }

    @Test func halfWrittenFilesOfAKilledAppGoAtTheNextStart() async throws {
        let fixture = try SyncFixture()
        let ipad = try fixture.device("ipad")
        let id = try await ipad.newBoard("Diary", "a")
        try await ipad.sync()
        let sync = ipad.root.appending(path: "Sync")
        for folder in [ipad.root, sync] {
            try Data("salary-note".utf8).write(to: folder.appending(path: ".\(UUID().uuidString).tmp"))
        }
        // Somebody else's.
        try Data("mine".utf8).write(to: ipad.root.appending(path: ".notes.tmp"))
        try await ipad.encrypt(id)
        let again = try ipad.relaunched()
        #expect(try leaks(in: again.root).isEmpty)
        #expect(FileManager.default.fileExists(atPath: again.root.appending(path: ".notes.tmp").path))
    }

    @Test func whatACrashLeftInTheMemoryOfSyncGoesAtTheNextStart() async throws {
        let fixture = try SyncFixture()
        let ipad = try fixture.device("ipad")
        let id = try await ipad.newBoard("Diary", "salary-note")
        try await ipad.library.setTags(id, ["tag-word"])
        try await ipad.sync()
        _ = try await ipad.library.encrypt(id, password: password, replica: await ipad.engine.replica(of: id))
        #expect(await ipad.engine.replica(of: id) != nil)

        let again = try ipad.relaunched()
        #expect(await again.engine.replica(of: id) == nil)
        #expect(try leaks(in: again.root).isEmpty)
        try await again.library.unlock(id, password: password)
        try await again.decrypt(id)
        try await again.sync()
        #expect(try await again.names(id) == ["salary-note"])
        #expect(try fixture.files(ending: ".board").count == 1)
    }

    @Test func anEncryptedBoardDeletedForGoodIsDeletedElsewhereToo() async throws {
        let fixture = try SyncFixture()
        let (ipad, mac) = (try fixture.device("ipad"), try fixture.device("mac"))
        let id = try await ipad.newBoard("Diary", "a")
        try await fixture.settle(ipad, mac)
        try await ipad.encrypt(id)
        try await ipad.library.delete(id)
        try await ipad.library.emptyRecentlyDeleted()
        try await fixture.settle(ipad, mac)
        #expect(await mac.titles().isEmpty)
    }
}
