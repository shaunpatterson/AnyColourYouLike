import Foundation
import Testing

@testable import AnyColourCore

/// Making a board smaller on one device while it is changed on another.
@Suite struct SmallerSyncTests {
    /// Two devices with the same two pictures on a board. When both change the same thing, the iPad wins or loses.
    private struct Desk {
        let sync: SyncFixture
        let ipad: SyncDevice
        let mac: SyncDevice
        let id: UUID
        let assets: [String]

        init(ipadWins: Bool) async throws {
            sync = try SyncFixture()
            (ipad, mac) = (try sync.device("ipad"), try sync.device("mac"))
            let ids = [UUID(), UUID()].sorted()
            await ipad.engine.become(ids[ipadWins ? 1 : 0])
            await mac.engine.become(ids[ipadWins ? 0 : 1])
            id = try await ipad.library.create(title: "Photos").id
            let store = await ipad.library.store(for: id)
            let files = [
                try await store.addAsset(StorageFixture.bytes("a", 100)),
                try await store.addAsset(StorageFixture.bytes("b", 100)),
            ]
            assets = files
            try await ipad.edit(id) {
                $0.items = [StorageFixture.picture(files[0], x: 0), StorageFixture.picture(files[1], x: 200)]
            }
            try await sync.settle(ipad, mac)
        }

        func shrinkOnIPad() async throws {
            await ipad.library.hold(id)
            let survey = try await ipad.library.survey(of: id, kind: StorageFixture.kind)
            _ = try await ipad.library.makeSmaller(
                id, survey.storage.files, removingBefore: .distantFuture, make: StorageFixture.smaller)
            await ipad.library.release(id)
        }

        func moveOnMac() async throws {
            try await mac.edit(id) { board in
                guard case .picture(var picture) = board.items[0].content else { return }
                picture.frame.x = 5_000
                board.items[0].content = .picture(picture)
            }
        }

        /// The board, once both have it and all its files.
        func agreed() async throws -> Board {
            for device in [ipad, mac] {
                for asset in try await device.board(id).assets {
                    _ = try await device.library.store(for: id).asset(asset)
                }
            }
            #expect(try await ipad.board(id) == mac.board(id))
            return try await ipad.board(id)
        }
    }

    /// Moving a picture here while it is made smaller there keeps the move, whichever would have won.
    @Test(arguments: [true, false], [true, false])
    func aSmallerFileGivesWayToAChangeMadeElsewhere(shrinksFirst: Bool, shrinkerWins: Bool) async throws {
        let desk = try await Desk(ipadWins: shrinkerWins)
        try await desk.shrinkOnIPad()
        try await desk.moveOnMac()
        if shrinksFirst {
            try await desk.sync.settle(desk.ipad, desk.mac)
        } else {
            try await desk.sync.settle(desk.mac, desk.ipad)
        }
        let board = try await desk.agreed()
        #expect(board.items[0].frame.x == 5_000)
        #expect(
            board.assets[0] == desk.assets[0] && board.assets[1] != desk.assets[1], "what nobody touched is smaller")
    }

    /// That it was made smaller once does not make what somebody did to it afterwards count for less.
    @Test func aPictureReplacedAfterItWasMadeSmallerIsNoLongerJustSmaller() async throws {
        let desk = try await Desk(ipadWins: true)
        try await desk.shrinkOnIPad()
        let new = try await desk.ipad.library.store(for: desk.id).addAsset(StorageFixture.bytes("c", 50))
        try await desk.ipad.edit(desk.id) { $0.items[0].content.asset = new }
        try await desk.moveOnMac()
        try await desk.sync.settle(desk.ipad, desk.mac)
        #expect(try await desk.agreed().assets[0] == new)
    }
}
