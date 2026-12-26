import AnyColourCore
import Foundation
import Network
import Testing

@testable import AnyColourUI

/// Joining by a typed address, with real TCP and TLS over the loopback interface. Nothing is announced.
@MainActor
@Suite(.serialized)
struct JoinByAddressTests {
    private static let code = "ABC234"

    private func sharing() async throws -> (host: AppModel, session: CollaborationSession) {
        let (host, session) = try await hosting("Plans")
        host.open(session, code: Self.code, name: nil)
        try await eventually("the port is open") { session.port != nil }
        return (host, session)
    }

    private func guest(at address: String, code: String = code) throws -> AppModel {
        let guest = try liveModel()
        try guest.joinLive(at: address, code: code)
        return guest
    }

    private func note(_ text: String) -> Item.Content {
        .sticky(Sticky(frame: Rect(x: 0, y: 0, width: 90, height: 90), text: text))
    }

    private func expect(_ failure: JoinFailure, _ guest: AppModel) async throws {
        try await eventually("the join fails") { guest.collaboration == nil }
        #expect(guest.error == failure.words)
        #expect(guest.editor == nil)
        await guest.refresh()
        #expect(guest.boards.isEmpty)
    }

    @Test(arguments: ["127.0.0.1", "[::1]", "localhost", "[fe80::1%lo0]"])
    func theRightCodeJoinsAndEditsGoBothWays(_ name: String) async throws {
        let (host, session) = try await sharing()
        let port = try #require(session.port)
        let guest = try guest(at: "\(name):\(port)", code: "abc 234")
        try await eventually("the board arrives") { sameBoard(host, guest) }
        #expect(session.participants == 2)
        guest.editor?.insert(note("from the guest"))
        try await eventually("the guest's note arrives") { sameBoard(host, guest) }
        host.editor?.insert(note("from the host"))
        try await eventually("the host's note arrives") { sameBoard(host, guest) }
        #expect(guest.editor?.board.items.count == 2)
        host.stopCollaboration()
        try await eventually("the guest hears the host stop") { guest.collaboration == nil }
    }

    @Test func afterTheConnectionDropsTheSameAddressAndCodeJoinAgain() async throws {
        let (host, session) = try await sharing()
        let port = try #require(session.port)
        let wire = try OtherServer(forwardingTo: port)
        let guest = try guest(at: "127.0.0.1:\(try await wire.start())")
        try await eventually("the board arrives") { sameBoard(host, guest) }
        wire.cut()
        try await eventually("both notice") { guest.collaboration == nil && session.participants == 1 }
        #expect(guest.error == "The connection to the host was lost.")
        host.editor?.insert(note("meanwhile"))
        #expect(session.port == port)
        try guest.joinLive(at: guest.joinAddress, code: Self.code)
        try await eventually("the board arrives again") { sameBoard(host, guest) }
        guest.editor?.insert(note("back again"))
        try await eventually("edits go on") { host.editor?.board.items.count == 2 && sameBoard(host, guest) }
        wire.stop()
        host.stopCollaboration()
    }

    @Test func thePortStaysTheSameWhenTheSystemHasClosedIt() async throws {
        let (host, session) = try await hosting("Plans")
        let listener = try CollaborationListener(code: Self.code, name: nil)
        session.whenEnded { listener.stop() }
        var ports: [NWEndpoint.Port] = []
        listener.start(
            onReady: { ports.append($0) }, onLink: { session.admit($0) }, onProblem: { host.error = $0 })
        try await eventually("the port is open") { ports.count == 1 }
        let address = "127.0.0.1:\(ports[0])"
        let first = try guest(at: address)
        try await eventually("the board arrives") { sameBoard(host, first) }
        listener.reopen()
        try await eventually("the port is open again") { ports.count == 2 }
        #expect(ports[0] == ports[1])
        let second = try guest(at: address)
        try await eventually("somebody else can join") { sameBoard(host, second) }
        host.editor?.insert(note("to both"))
        try await eventually("whoever was there still is") { sameBoard(host, first) && sameBoard(host, second) }
        #expect(session.participants == 3)
        host.stopCollaboration()
    }

    /// An iPad that wakes up has its port back a moment later, and nobody needs to hear that it was gone.
    @Test func aPortThatComesBackByItselfRaisesNoAlarm() async throws {
        let (host, session) = try await hosting("Plans")
        let listener = try CollaborationListener(code: Self.code, name: nil)
        session.whenEnded { listener.stop() }
        var ports: [NWEndpoint.Port] = []
        listener.start(
            onReady: { ports.append($0) }, onLink: { session.admit($0) }, onProblem: { host.error = $0 })
        try await eventually("the port is open") { ports.count == 1 }
        listener.changed(to: .failed(.posix(.ECONNABORTED)))
        try await eventually("the port is open again") { ports.count == 2 }
        #expect(ports[0] == ports[1])
        #expect(host.error == nil)
        host.stopCollaboration()
    }

    @Test func aPortThatStaysClosedIsSaidSo() async throws {
        let (host, session) = try await hosting("Plans")
        let listener = try CollaborationListener(code: Self.code, name: nil)
        session.whenEnded { listener.stop() }
        listener.start(onReady: { _ in }, onLink: { session.admit($0) }, onProblem: { host.error = $0 })
        // A second failure, as the first was followed by no recovery.
        listener.changed(to: .failed(.posix(.ECONNABORTED)))
        listener.changed(to: .failed(.posix(.ECONNABORTED)))
        try await eventually("the person is told") { host.error != nil }
        host.stopCollaboration()
    }

    @Test func aWrongCodeIsRefusedHoweverOftenItIsTried() async throws {
        let (host, session) = try await sharing()
        let port = try #require(session.port)
        for _ in 0..<10 {
            try await expect(.wrongCode, try guest(at: "127.0.0.1:\(port)", code: "ZZZ999"))
        }
        #expect(session.participants == 1)
        let friend = try guest(at: "127.0.0.1:\(port)")
        try await eventually("the right code still works") { sameBoard(host, friend) }
        host.stopCollaboration()
    }

    /// As with a board found nearby: only so many may be at the door, and only so many inside.
    @Test func theLimitsHoldForAnAddressToo() async throws {
        let (host, session) = try await sharing()
        let port = try #require(session.port)
        let door = try #require(NWEndpoint.Port(rawValue: port))
        let strangers = (0..<8).map { _ in NWConnection(host: .ipv4(.loopback), port: door, using: .tcp) }
        for stranger in strangers { stranger.start(queue: .main) }
        try await eventually("the strangers are at the door") { strangers.allSatisfy { $0.state == .ready } }
        try await expect(.hungUp, try guest(at: "127.0.0.1:\(port)", code: "ZZZ999"))
        for stranger in strangers { stranger.forceCancel() }

        let friends = (0..<CollaborationSession.guestLimit).map { _ in InMemoryLink.pair() }
        for friend in friends { session.admit(friend.host) }
        // Until the host has noticed that the strangers left, there is still no room at the door.
        var late = try guest(at: "127.0.0.1:\(port)")
        for _ in 0..<100 {
            try await eventually("the join fails") { late.collaboration == nil }
            guard late.error == JoinFailure.hungUp.words else { break }
            late = try guest(at: "127.0.0.1:\(port)")
        }
        try await expect(.turnedAway, late)
        host.stopCollaboration()
    }

    @Test(arguments: OtherServer.Habit.allCases)
    func somethingElseBehindThePortIsNotABoard(_ habit: OtherServer.Habit) async throws {
        let server = try OtherServer(habit)
        let address = try HostAddress("127.0.0.1:\(try await server.start())")
        let guest = try liveModel()
        let parameters = CollaborationNetwork.parameters(code: Self.code)
        let link = NetworkLink(NWConnection(to: try #require(address.endpoint), using: parameters))
        link.patience = .seconds(2)
        guest.joinSession(over: link)
        link.start()
        let expected: JoinFailure =
            switch habit {
            case .greets, .answersWeb, .talksNoise, .repeatsWhatItHears: .notABoard
            case .hangsUp: .hungUp
            case .saysNothing: .noAnswer
            }
        try await expect(expected, guest)
        server.stop()
    }

    @Test func aBoardThatIsNoLongerSharedSaysSo() async throws {
        let (host, session) = try await sharing()
        let port = try #require(session.port)
        host.stopCollaboration()
        let door = try #require(NWEndpoint.Port(rawValue: port))
        let probe = NWConnection(host: .ipv4(.loopback), port: door, using: .tcp)
        probe.start(queue: .main)
        try await eventually("the port is closed") {
            if case .waiting(.posix(.ECONNREFUSED)) = probe.state { return true }
            probe.restart()
            return false
        }
        probe.cancel()
        try await expect(.notShared, try guest(at: "127.0.0.1:\(port)"))
    }

    @Test func aNameThatDoesNotExistSaysSo() async throws {
        try await expect(.noSuchName, try guest(at: "no-such-device.invalid:52000"))
    }

    @Test func whatIsNotAnAddressIsNotTried() throws {
        let model = try liveModel()
        #expect(throws: HostAddress.Trouble.notAnAddress) { try model.joinLive(at: "over there", code: Self.code) }
        #expect(model.collaboration == nil)
        #expect(model.joinAddress.isEmpty)
    }
}
