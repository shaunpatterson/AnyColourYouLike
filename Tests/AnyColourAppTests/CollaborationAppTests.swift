import AnyColourCanvas
import AnyColourCore
import CoreGraphics
import Foundation
import Testing

@testable import AnyColourUI

/// Two ends of a connection inside one process, with the same size limits as the network.
@MainActor
final class InMemoryLink: CollaborationLink {
    var messageLimit = CollaborationMessage.sizeLimit
    var onMessage: ((Data) -> Void)?
    var onClose: (() -> Void)?
    private(set) var isClosed = false
    private(set) var received: [Data] = []
    private var other: InMemoryLink?

    static func pair() -> (host: InMemoryLink, guest: InMemoryLink) {
        let (a, b) = (InMemoryLink(), InMemoryLink())
        (a.other, b.other) = (b, a)
        return (a, b)
    }

    func send(_ message: Data) {
        guard !isClosed, let other, !other.isClosed else { return }
        guard message.count <= other.messageLimit else {
            other.hangUp()
            hangUp()
            return
        }
        other.received.append(message)
        other.onMessage?(message)
    }

    func close() {
        guard !isClosed else { return }
        isClosed = true
        other?.hangUp()
    }

    private func hangUp() {
        guard !isClosed else { return }
        isClosed = true
        onClose?()
    }
}

/// Lets queued work run until `condition` holds.
@MainActor
func eventually(_ what: String, _ condition: () -> Bool) async throws {
    let deadline = ContinuousClock.now + .seconds(30)
    while !condition() {
        try #require(ContinuousClock.now < deadline, "timed out waiting until \(what)")
        await Task.yield()
    }
}

/// The open boards look the same, whatever each library calls them.
@MainActor
func sameBoard(_ a: AppModel, _ b: AppModel) -> Bool {
    guard var mine = a.editor?.board, let theirs = b.editor?.board else { return false }
    mine.id = theirs.id
    return mine == theirs
}

@MainActor
private func model() throws -> AppModel {
    try AppModel(root: FileManager.default.temporaryDirectory.appending(path: "live-\(UUID().uuidString)"))
}

@MainActor
private func hosting(_ title: String = "Plans") async throws -> (AppModel, CollaborationSession) {
    let host = try model()
    await host.newBoard()
    host.editor?.rename(title)
    let session = try #require(await host.hostSession())
    return (host, session)
}

@MainActor
@discardableResult
private func join(_ session: CollaborationSession) async throws -> (AppModel, CollaborationSession) {
    let guest = try model()
    let link = InMemoryLink.pair()
    session.admit(link.host)
    let joined = guest.joinSession(over: link.guest)
    try await eventually("the board arrives") { joined.phase == .joined }
    return (guest, joined)
}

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
        let (host, session) = try await hosting()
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

    @Test func theHostPassesOneGuestsChangesAndPicturesToTheOthers() async throws {
        let (host, session) = try await hosting()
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
        let (host, session) = try await hosting()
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
        let guest = try model()
        let link = InMemoryLink.pair()
        let joined = guest.joinSession(over: link.guest)
        link.host.send(try CollaborationMessage.welcome(title: "Half").encoded())
        try await eventually("the board is made") { guest.boards.contains { $0.title == "Half" } }
        link.host.close()
        try await eventually("it is removed again") { joined.phase == .ended && guest.boards.isEmpty }
        #expect(guest.collaboration == nil)
        #expect(guest.error?.hasPrefix("Could not join") == true)
    }

    @Test(arguments: [
        Data([200]), Data("nonsense".utf8), Data(),
    ])
    func aGuestGivesUpOnAHostThatTalksNonsense(_ message: Data) async throws {
        let guest = try model()
        let link = InMemoryLink.pair()
        let joined = guest.joinSession(over: link.guest)
        link.host.send(message)
        try await eventually("it gives up and hangs up") { joined.phase == .ended && link.host.isClosed }
        #expect(guest.error != nil)
    }

    @Test func strangersWhoDoNotFollowTheProtocolAreDropped() async throws {
        let (host, session) = try await hosting()
        host.editor?.insert(box(0))
        let before = host.editor?.board
        var intruder = CollaborationDocument()
        intruder.merge(CollaborationDocument(sharing: Board(title: "x", items: [Item(content: box(9))])).state)
        let openings: [CollaborationMessage] = [
            .changes(intruder.state), .asset(Data([1])), .hello(version: 99), .ready,
            .asset(Data(count: CollaborationMessage.greetingLimit)),
        ]
        for opening in openings {
            let link = InMemoryLink.pair()
            session.admit(link.host)
            link.guest.send(try opening.encoded())
            try await eventually("the stranger is dropped") { link.guest.isClosed }
            #expect(link.guest.received.isEmpty, "a stranger is told nothing")
        }
        #expect(session.participants == 1)
        #expect(session.phase == .hosting)
        #expect(host.editor?.board == before)
    }

    /// Every later change needs a later clock, and there are none after the last: nobody could change anything again.
    @Test func aGuestWritingFromTheEndOfTimeIsDroppedAndTheOthersCarryOn() async throws {
        let (host, session) = try await hosting()
        let (guest, _) = try await join(session)
        let link = InMemoryLink.pair()
        session.admit(link.host)
        link.guest.send(try CollaborationMessage.hello(version: CollaborationMessage.version).encoded())
        try await eventually("the intruder is let in") { session.participants == 3 }
        let forged = Board(title: "x", items: [Item(content: box(9))])
        let state = CollaborationDocument(sharing: forged, after: 9_999_999_998).state
        link.guest.send(try CollaborationMessage.changes(state).encoded())
        try await eventually("the intruder is dropped") { link.guest.isClosed }
        host.editor?.insert(box(0))
        try await eventually("the others still hear of changes") { guest.editor?.board.items.count == 1 }
        #expect(sameBoard(host, guest))
        await host.close()
        await guest.close()
    }

    @Test func thereIsALimitToHowManyCanJoinAndOnlyHostsAdmit() async throws {
        let (_, session) = try await hosting()
        let waiting = (0..<CollaborationSession.guestLimit).map { _ in InMemoryLink.pair() }
        for link in waiting { session.admit(link.host) }
        let extra = InMemoryLink.pair()
        session.admit(extra.host)
        #expect(extra.host.isClosed)
        #expect(waiting.allSatisfy { !$0.host.isClosed })
        let (_, joined) = try await join(try await hosting().1)
        let refused = InMemoryLink.pair()
        joined.admit(refused.host)
        #expect(refused.host.isClosed)
    }

    @Test func hostingNeedsAnOpenBoardAndAsksOnlyOnce() async throws {
        let idle = try model()
        #expect(await idle.hostSession() == nil)
        await idle.shareLive()
        #expect(idle.collaboration == nil)
        let (host, session) = try await hosting()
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
