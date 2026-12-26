import Foundation
import Network

/// Waits for guests, announcing the board by name over Bonjour.
///
/// It has the same port for as long as it lives, because people have typed it on other devices. The system closes
/// the port when an iPad sleeps, and may do so when a network goes; then the same one is opened again.
@MainActor
final class CollaborationListener {
    private struct Events {
        let onReady: @MainActor (NWEndpoint.Port) -> Void
        let onLink: @MainActor (NetworkLink) -> Void
        let onProblem: @MainActor (String) -> Void
    }

    private static let pendingLimit = 8
    private static let pause = Duration.seconds(2)

    /// Connections still shaking hands.
    private var pending: [NetworkLink] = []
    private let code: String
    private let name: String?
    private var listener: NWListener
    private var port: NWEndpoint.Port?
    private var events: Events?
    /// Whether the port has closed and not been open again since.
    private var hasFailed = false
    /// Whether the person has been told that something is wrong, which once is enough for.
    private var hasComplained = false

    /// With no `name` nothing is announced; the port must be passed on some other way.
    init(code: String, name: String?) throws {
        (self.code, self.name) = (code, name)
        listener = try Self.listener(code: code, name: name, port: .any)
    }

    private static func listener(code: String, name: String?, port: NWEndpoint.Port) throws -> NWListener {
        let parameters = CollaborationNetwork.parameters(code: code)
        // Guests who are still connected would otherwise keep the port from being opened again.
        parameters.allowLocalEndpointReuse = port != .any
        let opened = try NWListener(using: parameters, on: port)
        if let name { opened.service = NWListener.Service(name: name, type: CollaborationNetwork.service) }
        return opened
    }

    func start(
        onReady: @escaping @MainActor (NWEndpoint.Port) -> Void,
        onLink: @escaping @MainActor (NetworkLink) -> Void, onProblem: @escaping @MainActor (String) -> Void
    ) {
        events = Events(onReady: onReady, onLink: onLink, onProblem: onProblem)
        listen()
    }

    func stop() {
        events = nil
        listener.cancel()
        for link in pending { link.close() }
        pending = []
    }

    /// Opens the port again, as the system has closed it.
    func reopen() {
        guard events != nil else { return }
        listener.cancel()
        do {
            listener = try Self.listener(code: code, name: name, port: port ?? .any)
            listen()
        } catch {
            retry()
        }
    }

    private func listen() {
        let current = listener
        current.stateUpdateHandler = { [weak self, weak current] state in
            MainActor.assumeIsolated {
                if let self, self.listener === current { self.changed(to: state) }
            }
        }
        current.newConnectionHandler = { [weak self] connection in
            MainActor.assumeIsolated { self?.accept(connection) }
        }
        current.start(queue: .main)
    }

    func changed(to state: NWListener.State) {
        switch state {
        case .ready:
            guard let actual = listener.port else { return }
            guard port == nil || port == actual else {
                retry()
                return
            }
            (port, hasFailed, hasComplained) = (actual, false, false)
            events?.onReady(actual)
        case .waiting: complain()
        case .failed: retry()
        default: break
        }
    }

    /// An iPad that wakes up has its port back in a moment. Only when that did not help is there something to say.
    private func retry() {
        if hasFailed { complain() }
        hasFailed = true
        Task { [weak self] in
            try? await Task.sleep(for: Self.pause)
            self?.reopen()
        }
    }

    private func complain() {
        guard !hasComplained else { return }
        hasComplained = true
        events?.onProblem("Nearby devices cannot reach this one. Check that local network access is allowed.")
    }

    private func accept(_ connection: NWConnection) {
        guard events != nil, pending.count < Self.pendingLimit else {
            connection.cancel()
            return
        }
        let link = NetworkLink(connection)
        pending.append(link)
        link.onReady = { [weak self, weak link] in
            guard let link else { return }
            self?.pending.removeAll { $0 === link }
            self?.events?.onLink(link)
        }
        link.onClose = { [weak self, weak link] in self?.pending.removeAll { $0 === link } }
        link.start()
    }
}
