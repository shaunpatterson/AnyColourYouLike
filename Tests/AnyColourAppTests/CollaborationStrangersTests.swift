import AnyColourCore
import Foundation
import Testing

@testable import AnyColourUI

/// Whoever is at the other end may not mean well, or not be this app at all.
@MainActor
struct CollaborationStrangersTests {
    private let box = Item.Content.shape(Shape(kind: .rectangle, frame: Rect(x: 0, y: 0, width: 60, height: 60)))

    @Test(arguments: [
        Data([200]), Data("nonsense".utf8), Data(),
    ])
    func aGuestGivesUpOnAHostThatTalksNonsense(_ message: Data) async throws {
        let guest = try liveModel()
        let link = InMemoryLink.pair()
        let joined = guest.joinSession(over: link.guest)
        link.host.send(message)
        try await eventually("it gives up and hangs up") { joined.phase == .ended && link.host.isClosed }
        #expect(guest.error != nil)
    }

    @Test func strangersWhoDoNotFollowTheProtocolAreDropped() async throws {
        let (host, session) = try await hosting("Plans")
        host.editor?.insert(box)
        let before = host.editor?.board
        var intruder = CollaborationDocument()
        intruder.merge(CollaborationDocument(sharing: Board(title: "x", items: [Item(content: box)])).state)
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
        let (host, session) = try await hosting("Plans")
        let (guest, _) = try await join(session)
        let link = InMemoryLink.pair()
        session.admit(link.host)
        link.guest.send(try CollaborationMessage.hello(version: CollaborationMessage.version).encoded())
        try await eventually("the intruder is let in") { session.participants == 3 }
        let forged = Board(title: "x", items: [Item(content: box)])
        let state = CollaborationDocument(sharing: forged, after: 9_999_999_998).state
        link.guest.send(try CollaborationMessage.changes(state).encoded())
        try await eventually("the intruder is dropped") { link.guest.isClosed }
        host.editor?.insert(box)
        try await eventually("the others still hear of changes") { guest.editor?.board.items.count == 1 }
        #expect(sameBoard(host, guest))
        await host.close()
        await guest.close()
    }

    @Test func thereIsALimitToHowManyCanJoinAndOnlyHostsAdmit() async throws {
        let (_, session) = try await hosting("Plans")
        let waiting = (0..<CollaborationSession.guestLimit).map { _ in InMemoryLink.pair() }
        for link in waiting { session.admit(link.host) }
        let extra = InMemoryLink.pair()
        session.admit(extra.host)
        #expect(extra.host.isClosed)
        #expect(waiting.allSatisfy { !$0.host.isClosed })
        let (_, joined) = try await join(try await hosting("Plans").1)
        let refused = InMemoryLink.pair()
        joined.admit(refused.host)
        #expect(refused.host.isClosed)
    }
}
