import AnyColourCore
import Foundation
import Network
import Testing

@testable import AnyColourUI

/// Real TCP and TLS over the loopback interface; nothing is announced on the network.
@MainActor
@Suite(.serialized)
struct CollaborationNetworkTests {
    private static func model() throws -> AppModel {
        try AppModel(root: FileManager.default.temporaryDirectory.appending(path: "net-\(UUID().uuidString)"))
    }

    /// A shared board waiting for guests; stopping the session stops the listening.
    private func listening(_ code: String) async throws -> (AppModel, NWEndpoint) {
        let host = try Self.model()
        await host.newBoard()
        let session = try #require(await host.hostSession())
        let listener = try CollaborationListener(code: code, name: nil)
        session.whenEnded { listener.stop() }
        var port: NWEndpoint.Port?
        listener.start(onReady: { port = $0 }, onLink: { session.admit($0) }, onProblem: { host.error = $0 })
        try await eventually("the listener is up") { port != nil }
        return (host, .hostPort(host: .ipv4(.loopback), port: try #require(port)))
    }

    @Test func boardsStayEqualOverTheNetworkWithTheRightCode() async throws {
        let (host, endpoint) = try await listening("ABC234")
        // Larger than a single packet, so that messages arrive in pieces.
        await host.attachFile(Data((0..<3_000_000).map { UInt8(truncatingIfNeeded: $0) }), named: "big.bin")
        let guest = try Self.model()
        guest.joinLive(endpoint, code: "abc 234")
        try await eventually("the board arrives") { sameBoard(host, guest) }
        #expect(guest.editor?.board.assets == host.editor?.board.assets)
        guest.editor?.insert(.sticky(Sticky(frame: Rect(x: 0, y: 0, width: 90, height: 90), text: "hello")))
        try await eventually("the note reaches the host") { sameBoard(host, guest) }
        host.editor?.selectAll()
        host.editor?.delete()
        try await eventually("the deletion reaches the guest") { guest.editor?.board.items.isEmpty == true }
        host.stopCollaboration()
        try await eventually("the guest hears the host stop") { guest.collaboration == nil }
        #expect(guest.error == "The host stopped sharing.")
    }

    @Test func aWrongCodeGetsNothing() async throws {
        let (host, endpoint) = try await listening("ABC234")
        let guest = try Self.model()
        guest.joinLive(endpoint, code: "ZZZ999")
        try await eventually("the join fails") { guest.collaboration == nil }
        #expect(guest.error?.hasPrefix("Could not join") == true)
        #expect(guest.editor == nil)
        await guest.refresh()
        #expect(guest.boards.isEmpty)
        #expect(host.collaboration?.participants == 1)
        host.stopCollaboration()
    }
}
