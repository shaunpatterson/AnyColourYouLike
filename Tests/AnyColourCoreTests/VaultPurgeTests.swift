import Foundation
import Testing

@testable import AnyColourCore

/// What deleting a board on another device does to it where it is encrypted.
@Suite struct VaultPurgeTests {
    /// How much the other device had heard of what was done to the encrypted board.
    enum Knowledge: CaseIterable { case nothing, everything }

    @Test(arguments: Knowledge.allCases, [true, false])
    func deletingAnOldCopyElsewhereNeverDestroysTheEncryptedBoard(_ knowledge: Knowledge, relaunch: Bool) async throws {
        let fixture = try SyncFixture()
        var ipad = try fixture.device("ipad")
        let mac = try fixture.device("mac")
        let id = try await ipad.newBoard("Diary", "a")
        try await fixture.settle(ipad, mac)
        try await ipad.encrypt(id)
        // Settled or not, the Mac never sees what is written from here on.
        try await ipad.sync()
        try await ipad.edit(id) { $0.reword("a", "weeks of work") }
        if knowledge == .everything { try await fixture.settle(ipad, mac) }
        if relaunch {
            ipad = try ipad.relaunched()
            try await ipad.library.unlock(id, password: VaultFixture.password)
        }
        try await mac.library.delete(id)
        try await mac.library.emptyRecentlyDeleted()
        for _ in 0..<2 { try await fixture.settle(mac, ipad) }

        let (live, deleted) = (await ipad.titles(), await ipad.deletedTitles())
        #expect(live == (knowledge == .nothing ? ["Diary"] : []))
        #expect(deleted == (knowledge == .nothing ? [] : ["Diary"]))
        #expect(try await ipad.names(id) == ["weeks of work"])
        #expect(await mac.titles().isEmpty)

        try await ipad.library.restore(id)
        try await fixture.settle(ipad, mac)
        #expect(await ipad.titles() == ["Diary"])
        // And its owner can still delete it for good.
        try await ipad.library.delete(id)
        try await ipad.library.emptyRecentlyDeleted()
        try await fixture.settle(ipad, mac)
        let left = await ipad.titles() + ipad.deletedTitles() + mac.titles()
        #expect(left.isEmpty)
    }

    @Test func syncingAndRelaunchingAreNotTakenForEdits() async throws {
        let fixture = try SyncFixture()
        let (ipad, mac) = (try fixture.device("ipad"), try fixture.device("mac"))
        let id = try await ipad.newBoard("Diary", "a")
        try await fixture.settle(ipad, mac)
        try await ipad.encrypt(id)
        try await fixture.settle(ipad, mac)
        try await mac.library.delete(id)
        try await mac.sync()
        let again = try ipad.relaunched()
        try await fixture.settle(again, mac)
        #expect(await again.deletedTitles() == ["Diary"], "nothing was changed since, so the deletion holds")
    }
}
