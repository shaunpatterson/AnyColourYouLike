import Foundation
import Testing

@testable import AnyColourCore

/// Two libraries and one folder, as on an iPad and a Mac.
@Suite struct SyncTests {
    @Test func boardsMadeOnEitherDeviceReachTheOther() async throws {
        let fixture = try SyncFixture()
        let (ipad, mac) = (try fixture.device("ipad"), try fixture.device("mac"))
        let first = try await ipad.newBoard("Plans", "a", "b")
        let second = try await mac.newBoard("Shopping", "milk")
        try await fixture.settle(ipad, mac)
        #expect(await ipad.titles() == ["Plans", "Shopping"])
        #expect(await mac.titles() == ["Plans", "Shopping"])
        #expect(try await mac.board(first) == ipad.board(first))
        #expect(try await mac.board(second) == ipad.board(second))
        #expect(try await mac.relaunched().board(first) == ipad.board(first))
    }

    @Test func editsToDifferentItemsMadeApartAreAllKept() async throws {
        let fixture = try SyncFixture()
        let (ipad, mac) = (try fixture.device("ipad"), try fixture.device("mac"))
        let id = try await ipad.newBoard("Plans", "a", "b", "c")
        try await fixture.settle(ipad, mac)

        try await ipad.edit(id) {
            $0.reword("a", "a from the iPad")
            $0.items.append(Item(content: .ink([sharedStroke(1, seed: 1)])))
            $0.paper = .grid
            $0.appearance = .dark
        }
        try await mac.edit(id) {
            $0.reword("b", "b from the Mac")
            $0.remove("c")
            $0.items.insert(Item(content: sharedBox(9, "new")), at: 0)
            $0.title = "Better plans"
        }
        try await fixture.settle(ipad, mac)

        let board = try await ipad.board(id)
        #expect(try await mac.board(id) == board)
        #expect(sharedTexts(board).sorted() == ["", "a from the iPad", "b from the Mac", "new"])
        #expect(sharedSeeds(board) == [1])
        #expect((board.title, board.paper, board.appearance) == ("Better plans", .grid, .dark))
        #expect(await ipad.titles() == ["Better plans"])
        let conflicts = try await ipad.conflicts(id) + mac.conflicts(id)
        #expect(conflicts.isEmpty)
    }

    @Test func aLineJoinsWhatItJoinedAfterBothItsEndsWereMoved() async throws {
        let fixture = try SyncFixture()
        let ((ipad, mac), id) = try await fixture.pair()
        try await ipad.edit(id) { board in
            let ends = board.items.map { Connector.End(item: $0.id, point: .zero) }
            board.items.append(Item(content: .connector(Connector(start: ends[0], end: ends[1]))))
        }
        try await fixture.settle(ipad, mac)
        try await ipad.edit(id) { $0.items[0].frame.y = 400 }
        try await mac.edit(id) { $0.items[1].frame = Rect(x: 600, y: 400, width: 50, height: 50) }
        try await fixture.settle(ipad, mac)
        for device in [ipad, mac] {
            guard case .connector(let line) = try await device.board(id).items[2].content else { return }
            #expect(line.start.point == Point(x: 50, y: 425) && line.end.point == Point(x: 600, y: 425))
        }
    }

    @Test func strokesAddedToTheSameInkAreAllKept() async throws {
        let fixture = try SyncFixture()
        let (ipad, mac) = (try fixture.device("ipad"), try fixture.device("mac"))
        let id = try await ipad.newBoard("Ink")
        let ink = UUID()
        try await ipad.edit(id) { $0.items = [Item(id: ink, content: .ink([sharedStroke(0, seed: 1)]))] }
        try await fixture.settle(ipad, mac)
        for (device, seed) in [(ipad, UInt32(2)), (mac, 3)] {
            try await device.edit(id) {
                $0.items = [Item(id: ink, content: .ink([sharedStroke(0, seed: 1), sharedStroke(9, seed: seed)]))]
            }
        }
        try await fixture.settle(ipad, mac)
        #expect(sharedSeeds(try await ipad.board(id)).sorted() == [1, 2, 3])
        #expect(try await mac.board(id) == ipad.board(id))
    }

    /// Whichever device syncs first, the same edit wins, and whoever made the other one still has it.
    @Test(arguments: [true, false], [true, false])
    func theSameItemEditedTwiceKeepsTheLosingSideInHistory(ipadFirst: Bool, ipadWins: Bool) async throws {
        let fixture = try SyncFixture()
        let (ipad, mac) = (try fixture.device("ipad"), try fixture.device("mac"))
        // Both will have made one change since they last agreed, so their identifiers decide.
        let ids = [UUID(), UUID()].sorted()
        await ipad.engine.become(ids[ipadWins ? 1 : 0])
        await mac.engine.become(ids[ipadWins ? 0 : 1])
        let id = try await ipad.newBoard("Plans", "a", "b")
        try await fixture.settle(ipad, mac)
        try await ipad.edit(id) { $0.reword("a", "from the iPad") }
        try await mac.edit(id) { $0.reword("a", "from the Mac") }
        if ipadFirst { try await fixture.settle(ipad, mac) } else { try await fixture.settle(mac, ipad) }

        let names = try await ipad.names(id)
        #expect(try await mac.names(id) == names)
        #expect(names == ["b", ipadWins ? "from the iPad" : "from the Mac"])
        let lost = ["b", ipadWins ? "from the Mac" : "from the iPad"]
        let (loser, winner) = ipadWins ? (mac, ipad) : (ipad, mac)
        #expect(try await loser.conflicts(id) == [lost])
        #expect(try await winner.conflicts(id).allSatisfy { $0 == lost })

        let version = try #require(try await loser.library.versions(of: id).first { $0.label != nil })
        try await loser.library.restore(version: version.id, of: id)
        try await fixture.settle(mac, ipad)
        #expect(try await winner.names(id) == lost)
        #expect(try await loser.conflicts(id).count == 1, "choosing the other side is not another conflict")
    }

    @Test func anItemDeletedHereAndEditedThereComesBack() async throws {
        let fixture = try SyncFixture()
        let (ipad, mac) = (try fixture.device("ipad"), try fixture.device("mac"))
        let id = try await ipad.newBoard("Plans", "a", "b", "c")
        let ink = Item(content: .ink([sharedStroke(0, seed: 7)]))
        try await ipad.edit(id) { $0.items.append(ink) }
        try await fixture.settle(ipad, mac)
        try await ipad.edit(id) { $0.items.removeAll() }
        try await mac.edit(id) {
            $0.reword("b", "b, edited")
            $0.items[$0.items.count - 1].meta.comment = "keep"
        }
        try await fixture.settle(ipad, mac)
        #expect(try await mac.names(id) == ["", "b, edited"])
        #expect(sharedSeeds(try await mac.board(id)) == [7])
        #expect(try await ipad.board(id) == mac.board(id))

        // What came back can be changed again, by either.
        for device in [mac, ipad] {
            try await device.edit(id) { $0.items[$0.items.count - 1].meta.votes = ($0.items.last?.meta.votes ?? 0) + 1 }
            try await fixture.settle(mac, ipad)
            #expect(try await ipad.board(id) == mac.board(id))
        }
        #expect(try await ipad.board(id).items.last?.meta.votes == 2)

        // Deleted by somebody who had seen the edit, it stays deleted.
        try await ipad.edit(id) { $0.remove("b, edited") }
        try await fixture.settle(ipad, mac)
        #expect(try await mac.names(id) == [""])
    }

    @Test func aThirdDeviceGetsEverythingFromWhoeverIsThere() async throws {
        let fixture = try SyncFixture()
        let (ipad, mac, old) = (try fixture.device("ipad"), try fixture.device("mac"), try fixture.device("old"))
        let id = try await ipad.newBoard("Plans", "a", "b", "c")
        try await fixture.settle(ipad, mac, old)
        try await ipad.edit(id) { $0.reword("a", "1") }
        try await mac.edit(id) { $0.reword("b", "2") }
        try await old.edit(id) { $0.reword("c", "3") }
        // The iPad and the old device are never switched on at the same time as each other.
        try await ipad.sync()
        try await mac.sync()
        try await old.sync()
        #expect(try await old.names(id) == ["1", "2", "3"])
        try await fixture.settle(mac, ipad)
        #expect(try await ipad.board(id) == old.board(id))
        #expect(try await mac.board(id) == old.board(id))
    }

    @Test func syncingAgainChangesNothing() async throws {
        let fixture = try SyncFixture()
        let (ipad, mac) = (try fixture.device("ipad"), try fixture.device("mac"))
        let id = try await ipad.newBoard("Plans", "a", "b")
        _ = try await mac.newBoard("Other", "c")
        let asset = try await ipad.library.store(for: id).addAsset(Data("pixels".utf8))
        try await ipad.edit(id) {
            $0.items.append(
                Item(content: .file(FileCard(frame: Rect(x: 0, y: 0, width: 9, height: 9), asset: asset, name: "f"))))
        }
        try await ipad.library.createFolder(name: "Work")
        try await fixture.settle(ipad, mac)
        try await ipad.edit(id) { $0.reword("a", "x") }
        try await mac.edit(id) { $0.reword("a", "y") }
        try await fixture.settle(ipad, mac)

        let before = try fixture.contents()
        let boards = (await ipad.library.boards(), await mac.library.boards())
        let revision = try await mac.library.store(for: id).revision()
        for device in [ipad, mac, try ipad.relaunched(), try mac.relaunched()] {
            let report = try await device.sync()
            #expect(report.waiting == 0 && report.problems.isEmpty)
        }
        #expect(try fixture.contents() == before)
        #expect(await ipad.library.boards() == boards.0)
        #expect(await mac.library.boards() == boards.1)
        #expect(try await mac.library.store(for: id).revision() == revision)
    }

    /// Edits and syncs in any order end with every device showing the same.
    @Test(arguments: 0..<20)
    func randomSessionsAgreeInTheEnd(seed: Int) async throws {
        var random = ShuffleGenerator(state: UInt64(seed))
        let fixture = try SyncFixture()
        let devices = [try fixture.device("a"), try fixture.device("b"), try fixture.device("c")]
        let id = try await devices[0].newBoard("Plans", "1", "2", "3", "4")
        try await fixture.settle(devices[0], devices[1], devices[2])
        for step in 0..<30 {
            let device = devices[Int.random(in: 0..<devices.count, using: &random)]
            switch Int.random(in: 0..<10, using: &random) {
            case 0: try await device.library.delete(id)
            case 1: try await device.library.restore(id)
            case 2...6: try await device.edit(id) { $0.scramble(step, using: &random) }
            default: try await device.sync()
            }
        }
        for _ in 0..<2 { try await fixture.settle(devices[0], devices[1], devices[2]) }
        let info = try await devices[0].info(id)
        let board = try await devices[0].board(id)
        for device in devices.dropFirst() {
            #expect(try await device.board(id) == board)
            #expect(try await device.info(id).deleted == info.deleted)
        }
        let before = try fixture.contents()
        try await fixture.settle(devices[0], devices[1], devices[2])
        #expect(try fixture.contents() == before)
    }
}
