import Foundation
import Testing

@testable import AnyColourCore

/// Work that only one device has, and files that somebody may still need.
@Suite struct SyncSafetyTests {
    private let files = FileManager.default

    /// The placeholder iCloud leaves in a file's stead until it is downloaded.
    private func putAway(_ file: URL) throws -> URL {
        let placeholder = file.deletingLastPathComponent().appending(path: ".\(file.lastPathComponent).icloud")
        try files.moveItem(at: file, to: placeholder)
        return placeholder
    }

    @Test func aFileIsNotDeletedWhileADeviceThatMayUseItCannotBeHeard() async throws {
        let fixture = try SyncFixture()
        let ((ipad, mac), id) = try await fixture.pair()
        let asset = try await ipad.library.store(for: id).addAsset(Data("pixels".utf8))
        try await ipad.edit(id) { $0.items.append(syncedFile(asset)) }
        try await fixture.settle(ipad, mac)

        let device = await mac.engine.state.device.uuidString
        let index = try #require(try fixture.files(ending: "index").first { $0.path.contains(device) })
        let placeholder = try putAway(index)
        try await ipad.edit(id) { $0.items.removeLast() }
        #expect(try await ipad.sync().waiting == 1)
        #expect(try fixture.files(ending: ".bin").count == 1)

        try files.moveItem(at: placeholder, to: index)
        try await fixture.settle(mac, ipad)
        #expect(try fixture.files(ending: ".bin").isEmpty)
    }

    @Test func aFileICloudHasPutAwayIsNotSentAgain() async throws {
        let fixture = try SyncFixture()
        let ((ipad, _), id) = try await fixture.pair()
        let asset = try await ipad.library.store(for: id).addAsset(Data("pixels".utf8))
        try await ipad.edit(id) { $0.items.append(syncedFile(asset)) }
        try await ipad.sync()
        _ = try putAway(try #require(try fixture.files(ending: ".bin").first))
        try await ipad.edit(id) { $0.reword("a", "x") }
        try await ipad.sync()
        #expect(try fixture.files(ending: ".bin").isEmpty)
    }

    /// The device that made the losing edit may never come back, so whoever finds the clash keeps its side.
    @Test func theLosingSideIsKeptByTheDeviceThatWins() async throws {
        let fixture = try SyncFixture()
        let (ipad, mac) = (try fixture.device("ipad"), try fixture.device("mac"))
        let ids = [UUID(), UUID()].sorted()
        await ipad.engine.become(ids[0])
        await mac.engine.become(ids[1])
        let id = try await ipad.newBoard("Plans", "a", "b")
        try await fixture.settle(ipad, mac)
        try await ipad.edit(id) { $0.reword("a", "from the iPad") }
        try await mac.edit(id) { $0.reword("a", "from the Mac") }
        try await ipad.sync()
        try await mac.sync()
        #expect(try await mac.names(id) == ["b", "from the Mac"])
        #expect(try await mac.conflicts(id) == [["b", "from the iPad"]])
    }

    @Test(arguments: [true, false])
    func inkRubbedOutHereAndCommentedOnThereComesBack(eraserFirst: Bool) async throws {
        let fixture = try SyncFixture()
        let ((ipad, mac), id) = try await fixture.pair()
        try await ipad.edit(id) {
            $0.items = [Item(content: .ink([sharedStroke(0, seed: 7), sharedStroke(9, seed: 8)]))]
        }
        try await fixture.settle(ipad, mac)
        try await ipad.edit(id) { $0.items = [] }
        try await mac.edit(id) { $0.items[0].meta.comment = "keep" }
        if eraserFirst { try await fixture.settle(ipad, mac) } else { try await fixture.settle(mac, ipad) }
        for device in [ipad, mac] { #expect(sharedSeeds(try await device.board(id)) == [7, 8]) }
    }

    @Test func settingsChangedOnBothSidesAreKeptToo() async throws {
        let fixture = try SyncFixture()
        let ((ipad, mac), id) = try await fixture.pair()
        try await ipad.edit(id) { board in
            board.layers = [Layer(name: "layer")]
            board.scenes = [BoardScene(name: "scene", rect: Rect(x: 0, y: 0, width: 9, height: 9))]
        }
        try await fixture.settle(ipad, mac)
        let arrived = try await mac.board(id)
        #expect(arrived.layers.map(\.name) == ["layer"] && arrived.scenes.map(\.name) == ["scene"])

        for (index, change) in [
            { $0.title = $1 ? "iPad" : "Mac" }, { $0.background = $1 ? .red : .green },
            { $0.paper = $1 ? .lines : .grid },
            {
                $0.layers[0].name = $1 ? "iPad" : "Mac"
            },
        ].enumerated() as EnumeratedSequence<[(inout Board, Bool) -> Void]> {
            try await ipad.edit(id) { change(&$0, true) }
            try await mac.edit(id) { change(&$0, false) }
            try await fixture.settle(ipad, mac)
            #expect(try await ipad.board(id) == mac.board(id))
            // One side's version was replaced, and whoever made it can go back to it.
            let kept = try await ipad.conflicts(id).count + mac.conflicts(id).count
            #expect(kept > index)
        }
    }

    @Test func aClashWithADeviceNeverHeardFromBeforeIsNoticed() async throws {
        let fixture = try SyncFixture()
        let (ipad, mac) = (try fixture.device("ipad"), try fixture.device("mac"))
        let ids = [UUID(), UUID()].sorted()
        await ipad.engine.become(ids[0])
        await mac.engine.become(ids[1])
        let id = try await ipad.newBoard("Plans", "a", "b")
        try await ipad.sync()
        try await mac.sync()
        try await mac.edit(id) { $0.reword("a", "from the Mac") }
        try await mac.sync()
        try await ipad.edit(id) { $0.reword("a", "from the iPad") }
        try await ipad.sync()
        let (names, kept) = (try await ipad.names(id), try await ipad.conflicts(id))
        #expect(Set(names + kept.joined()) == ["b", "from the iPad", "from the Mac"], "both are still on the iPad")
    }

    @Test func aBoardDamagedHereIsReportedAndTheOthersStillSync() async throws {
        let fixture = try SyncFixture()
        let ((ipad, mac), id) = try await fixture.pair()
        let fine = try await ipad.newBoard("Fine", "c")
        try await fixture.settle(ipad, mac)
        try Data("damaged".utf8).write(to: mac.library.packageURL(for: id).appending(path: "manifest.json"))
        for board in [id, fine] { try await ipad.edit(board) { $0.items.removeLast() } }
        try await ipad.sync()
        let problems = try await mac.sync().problems
        #expect(problems.first == "“Plans” could not be read, so its changes were not synced.")
        #expect(problems.count == 2, "nor could it be brought up to date")
        #expect(try await mac.names(fine).isEmpty)
        try await fixture.settle(mac, ipad)
        #expect(try await ipad.names(id) == ["a"])
    }

    @Test func whatSyncRemembersOfABoardIsMadeAgainWhenLost() async throws {
        let fixture = try SyncFixture()
        let ((ipad, _), id) = try await fixture.pair()
        try files.removeItem(at: ipad.root.appending(path: "Sync/\(id).board"))
        try files.removeItem(at: fixture.shared)
        try await ipad.sync()
        let late = try fixture.device("late")
        #expect(try await late.sync().waiting == 0, "nobody is told to expect a board that is not there")
        try await ipad.sync()
        try await late.sync()
        #expect(try await late.names(id) == ["a", "b"])
    }

    @Test func aBoardIsFreeOnlyWhenEverybodyHasFinishedWithIt() async throws {
        let fixture = try SyncFixture()
        let ((ipad, mac), id) = try await fixture.pair()
        try await ipad.edit(id) { $0.reword("a", "x") }
        try await ipad.sync()
        // Open on screen, and being changed by a shortcut as well.
        for _ in 0..<2 { await mac.library.hold(id) }
        await mac.library.release(id)
        #expect(try await mac.sync().waiting == 1)
        #expect(try await mac.names(id) == ["a", "b"])
        await mac.library.release(id)
        #expect(try await mac.sync().waiting == 0)
        #expect(try await mac.names(id) == ["b", "x"])
    }

    @Test func whatSyncChangesIsInHistoryAndStillThereAfterARelaunch() async throws {
        let fixture = try SyncFixture()
        let ((ipad, mac), id) = try await fixture.pair()
        try await ipad.edit(id) {
            $0.title = "Better plans"
            $0.items = []
        }
        try await ipad.sync()
        try await mac.sync()
        #expect(try await mac.relaunched().titles() == ["Better plans"])
        let version = try #require(try await mac.library.versions(of: id).first)
        #expect(sharedTexts(try await mac.library.restore(version: version.id, of: id)) == ["a", "b"])
    }

    @Test func renamingABoardFromTheListReachesTheOthersAndLeavesItFreeToSync() async throws {
        let fixture = try SyncFixture()
        let ((ipad, mac), id) = try await fixture.pair()
        try await mac.library.rename(id, to: "Better plans")
        try await fixture.settle(mac, ipad)
        #expect(await ipad.titles() == ["Better plans"])
        try await ipad.edit(id) { $0.reword("a", "x") }
        try await fixture.settle(ipad, mac)
        #expect(try await mac.names(id) == ["b", "x"])
    }
}
