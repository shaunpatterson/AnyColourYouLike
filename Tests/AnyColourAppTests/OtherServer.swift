import Foundation
import Network
import Testing

/// Something on this machine that is not a shared board, but answers on a port.
@MainActor
final class OtherServer {
    enum Habit: CaseIterable {
        case greets, answersWeb, talksNoise, repeatsWhatItHears, hangsUp
        /// Takes the connection, and never says a word.
        case saysNothing
    }

    private let listener: NWListener
    private var connections: [NWConnection] = []
    private let onConnection: (OtherServer, NWConnection) -> Void

    init(_ onConnection: @escaping (OtherServer, NWConnection) -> Void) throws {
        listener = try NWListener(using: .tcp)
        self.onConnection = onConnection
    }

    convenience init(_ habit: Habit) throws {
        try self.init { server, connection in server.act(habit, on: connection) }
    }

    /// Passes everything on to another port, so that a test can pull the plug.
    convenience init(forwardingTo port: UInt16) throws {
        try self.init { server, connection in
            guard let door = NWEndpoint.Port(rawValue: port) else { return }
            let onwards = NWConnection(host: .ipv4(.loopback), port: door, using: .tcp)
            server.keep(onwards)
            server.pump(from: connection, to: onwards)
            server.pump(from: onwards, to: connection)
        }
    }

    /// The port it is on, once it is.
    func start() async throws -> UInt16 {
        listener.newConnectionHandler = { [weak self] connection in
            MainActor.assumeIsolated {
                guard let self else { return }
                self.keep(connection)
                self.onConnection(self, connection)
            }
        }
        listener.start(queue: .main)
        try await eventually("the other server is up") { self.listener.state == .ready }
        return try #require(listener.port).rawValue
    }

    /// Breaks every connection without a goodbye.
    func cut() {
        for connection in connections { connection.forceCancel() }
        connections = []
    }

    func stop() {
        listener.cancel()
        cut()
    }

    private func keep(_ connection: NWConnection) {
        connections.append(connection)
        connection.start(queue: .main)
    }

    private func act(_ habit: Habit, on connection: NWConnection) {
        switch habit {
        case .greets: connection.send(content: Data("SSH-2.0-OpenSSH_9.9\r\n".utf8), completion: .idempotent)
        case .answersWeb:
            connection.send(
                content: Data("HTTP/1.1 400 Bad Request\r\nConnection: close\r\n\r\n".utf8), isComplete: true,
                completion: .idempotent)
        case .talksNoise:
            connection.send(
                content: Data((0..<4_000).map { UInt8(truncatingIfNeeded: $0 &* 167) }), completion: .idempotent)
        case .repeatsWhatItHears: pump(from: connection, to: connection)
        case .hangsUp: connection.forceCancel()
        case .saysNothing: break
        }
    }

    private func pump(from: NWConnection, to: NWConnection) {
        from.receive(minimumIncompleteLength: 1, maximumLength: 65_536) { [weak self] data, _, isOver, error in
            MainActor.assumeIsolated {
                if let data { to.send(content: data, completion: .idempotent) }
                if isOver || error != nil { to.cancel() } else { self?.pump(from: from, to: to) }
            }
        }
    }
}
