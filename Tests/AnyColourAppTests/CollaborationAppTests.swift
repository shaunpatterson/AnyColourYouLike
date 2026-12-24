import AnyColourCanvas
import AnyColourCore
import CoreGraphics
import Foundation
import Testing

@testable import AnyColourUI

private func box(_ x: Double) -> Item.Content {
    .shape(Shape(kind: .rectangle, frame: Rect(x: x, y: 0, width: 60, height: 60)))
}

private func stroke(_ y: Double, seed: UInt32) -> Stroke {
    let points = [0.0, 80].map { x in
        StrokePoint(
            x: x, y: y, timeOffset: 0, width: 4, height: 4, opacity: 1, force: 1, azimuth: 0, altitude: 1,
            secondaryScale: 1, threshold: 0)
    }
    return Stroke(inkType: "com.apple.ink.pen", color: .black, createdAt: 1, randomSeed: seed, points: points)
}

@MainActor
private func picture(_ color: RGBA) throws -> Data {
    let content = Item.Content.shape(
        Shape(kind: .rectangle, frame: Rect(x: 0, y: 0, width: 20, height: 20), fill: color))
    return try Exporter.png(Board(title: "p", items: [Item(content: content)]), images: [:], longestSide: 40)
}

@MainActor
private func assets(_ model: AppModel) -> [String] { model.editor?.board.assets ?? [] }

@MainActor
struct CollaborationAppTests {
    @Test func twoAppsStayEqualThroughEditsAndFilesOnBothSides() async throws {
        let (host, session) = try await hosting("Plans")
        await host.insertFile(try picture(.red))
        host.editor?.insert(box(0))
        let (guest, joined) = try await join(session)
        #expect(guest.editor?.board.title == "Plans")
        #expect(sameBoard(host, guest))
        #expect(Set(guest.images.keys) == Set(assets(host)))
        try await eventually("both count two") { session.participants == 2 && joined.participants == 2 }

        // Both edit before either has heard from the other.
        host.editor?.addStroke(stroke(100, seed: 1))
        guest.editor?.insert(box(200))
        guest.editor?.setPaper(.grid)
        try await eventually("they agree") {
            sameBoard(host, guest) && host.editor?.board.items.count == 4 && host.editor?.board.paper == .grid
        }
        await guest.insertFile(try picture(.blue))
        await guest.attachFile(Data("minutes".utf8), named: "minutes.txt")
        try await eventually("the guest's files reach the host") {
            sameBoard(host, guest) && assets(host).count == 3 && host.images.count == 2
        }
        let card = try #require(
            host.editor?.board.items.compactMap { item in
                if case .file(let card) = item.content { card } else { nil }
            }.first)
        let preview = try #require(await host.previewURL(for: card))
        #expect(try String(contentsOf: preview, encoding: .utf8) == "minutes")

        // Undo on the host takes back the host's stroke, not anything of the guest's.
        host.editor?.undo()
        try await eventually("the stroke goes from both") {
            sameBoard(host, guest) && guest.editor?.board.items.count == 5
        }

        let id = try #require(guest.editor?.board.id)
        guest.stopCollaboration()
        #expect(guest.collaboration == nil)
        try await eventually("the host is alone") { session.participants == 1 }
        host.editor?.insert(box(400))
        await guest.open(id)
        #expect(guest.editor?.board.items.count == 5, "the board stays, as it was when the guest left")
        #expect(guest.error == nil)
    }

    /// The line is let go on both screens, though the last one to change it had it attached.
    @Test func bringingBackWhatALineWasAttachedToLooksTheSameToEverybody() async throws {
        let (host, session) = try await hosting("Plans")
        let mine = try #require(host.editor)
        let note = mine.insert(box(0))
        let line = mine.insert(
            .connector(Connector(start: .init(item: note, point: .zero), end: .init(point: Point(x: 300, y: 300)))))
        let (guest, joined) = try await join(session)
        mine.selection = [note]
        mine.delete()
        guest.editor?.rename("Later")
        joined.publish()
        guest.editor?.setComment("Mine", of: line)
        joined.publish()
        session.publish()
        try await eventually("they agree") { sameBoard(host, guest) && mine.item(line)?.meta.comment == "Mine" }
        #expect(mine.item(note) == nil)
        mine.undo()
        session.publish()
        try await eventually("they agree again") { sameBoard(host, guest) && guest.editor?.item(note) != nil }
    }

    /// Whoever drew the line had not heard yet that the note is elsewhere.
    @Test func whoeverJoinsLaterSeesLinesWhereTheOthersDo() async throws {
        let (host, session) = try await hosting("Plans")
        let mine = try #require(host.editor)
        let note = mine.insert(box(0))
        let (guest, joined) = try await join(session)
        mine.selection = [note]
        mine.move(by: Point(x: 0, y: 900))
        guest.editor?.insert(
            .connector(Connector(start: .init(item: note, point: .zero), end: .init(point: Point(x: 300, y: 300)))))
        joined.publish()
        session.publish()
        try await eventually("they agree") { sameBoard(host, guest) && mine.board.items.count == 2 }
        let (late, _) = try await join(session)
        #expect(sameBoard(host, late))
    }

    @Test func theHostPassesOneGuestsChangesAndPicturesToTheOthers() async throws {
        let (host, session) = try await hosting("Plans")
        let (first, one) = try await join(session)
        let (second, two) = try await join(session)
        try await eventually("everyone counts three") {
            [session, one, two].allSatisfy { $0.participants == 3 }
        }
        await first.insertFile(try picture(.green))
        try await eventually("the picture is everywhere") {
            sameBoard(first, second) && sameBoard(first, host) && second.images.count == 1
        }
        second.editor?.selectAll()
        second.editor?.delete()
        try await eventually("the deletion is everywhere") {
            host.editor?.board.items.isEmpty == true && first.editor?.board.items.isEmpty == true
        }
        second.editor?.undo()
        try await eventually("and undone everywhere") {
            sameBoard(first, host) && sameBoard(first, second) && first.editor?.board.items.count == 1
        }
    }

    @Test func closingTheSharedBoardEndsTheSessionForEveryone() async throws {
        let (host, session) = try await hosting("Plans")
        let (guest, joined) = try await join(session)
        host.editor?.insert(box(0))
        await host.newBoard()
        try await eventually("the guest hears") { joined.phase == .ended }
        #expect(host.collaboration == nil)
        #expect(session.phase == .ended)
        #expect(guest.collaboration == nil)
        #expect(guest.error == "The host stopped sharing.")
        #expect(guest.editor?.board.items.count == 1, "the last change still arrived")
    }

    @Test func aFailedJoinLeavesNoBoardBehind() async throws {
        let guest = try liveModel()
        let link = InMemoryLink.pair()
        let joined = guest.joinSession(over: link.guest)
        link.host.send(try CollaborationMessage.welcome(title: "Half").encoded())
        try await eventually("the board is made") { guest.boards.contains { $0.title == "Half" } }
        link.host.close()
        try await eventually("it is removed again") { joined.phase == .ended && guest.boards.isEmpty }
        #expect(guest.collaboration == nil)
        #expect(guest.error?.hasPrefix("Could not join") == true)
    }

    @Test func hostingNeedsAnOpenBoardAndAsksOnlyOnce() async throws {
        let idle = try liveModel()
        #expect(await idle.hostSession() == nil)
        await idle.shareLive()
        #expect(idle.collaboration == nil)
        let (host, session) = try await hosting("Plans")
        #expect(await host.hostSession() === session)
    }

    @Test func sharingShowsACodeUntilStopped() async throws {
        let (host, session) = try await hosting("A board with a very long name — ünïcödé all the way to the end")
        await host.shareLive()
        let code = try #require(session.passcode)
        #expect(code.count == CollaborationNetwork.codeLength)
        await host.shareLive()
        #expect(session.passcode == code, "the code others were given stays good")
        #expect(CollaborationNetwork.normalized(" \(code.lowercased().prefix(3))-\(code.dropFirst(3)) ") == code)
        host.stopCollaboration()
        #expect(host.collaboration == nil)
        #expect(session.phase == .ended)
    }
}
