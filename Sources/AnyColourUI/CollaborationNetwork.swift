import AnyColourCore
import CryptoKit
import Foundation
import Network
import Security

/// How devices reach each other: Bonjour to find a host, TCP with TLS keyed by the host's code.
enum CollaborationNetwork {
    /// Also listed in the app's `NSBonjourServices`.
    static let service = "_anycolour._tcp"
    static let codeLength = 6
    /// No letters or digits that are easily taken for one another.
    private static let alphabet = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
    /// Slows down guessing the code from a recorded connection.
    private static let stretches = 50_000

    static func makeCode() -> String {
        String((0..<codeLength).compactMap { _ in alphabet.randomElement() })
    }

    static func normalized(_ code: String) -> String {
        code.uppercased().filter { !$0.isWhitespace && $0 != "-" }
    }

    /// Both ends must derive the same key from the code, or the TLS handshake fails.
    static func parameters(code: String) -> NWParameters {
        var key = SHA256.hash(data: Data("AnyColour live \(normalized(code))".utf8))
        for _ in 0..<stretches { key = key.withUnsafeBytes { SHA256.hash(data: $0) } }
        let tls = NWProtocolTLS.Options()
        let options = tls.securityProtocolOptions
        sec_protocol_options_add_pre_shared_key(
            options, key.withUnsafeBytes { DispatchData(bytes: $0) } as __DispatchData,
            Data("AnyColour".utf8).withUnsafeBytes { DispatchData(bytes: $0) } as __DispatchData)
        if let suite = tls_ciphersuite_t(rawValue: UInt16(TLS_PSK_WITH_AES_128_GCM_SHA256)) {
            sec_protocol_options_append_tls_ciphersuite(options, suite)
        }
        sec_protocol_options_set_min_tls_protocol_version(options, .TLSv12)
        sec_protocol_options_set_max_tls_protocol_version(options, .TLSv12)
        let tcp = NWProtocolTCP.Options()
        tcp.enableKeepalive = true
        tcp.keepaliveIdle = 5
        tcp.keepaliveInterval = 2
        tcp.keepaliveCount = 3
        let parameters = NWParameters(tls: tls, tcp: tcp)
        parameters.includePeerToPeer = true
        return parameters
    }
}

/// A connection carrying messages, each preceded by its length in four bytes.
@MainActor
final class NetworkLink: CollaborationLink {
    var messageLimit = CollaborationMessage.sizeLimit
    var onMessage: ((Data) -> Void)?
    var onClose: (() -> Void)?
    var onReady: (() -> Void)?

    private static let patience = Duration.seconds(20)
    private static let lingering = Duration.seconds(10)
    private let connection: NWConnection
    private var isReady = false
    private var isClosed = false

    init(_ connection: NWConnection) {
        self.connection = connection
    }

    func start() {
        connection.stateUpdateHandler = { [weak self] state in
            MainActor.assumeIsolated { self?.changed(to: state) }
        }
        connection.start(queue: .main)
        Task { [weak self] in
            try? await Task.sleep(for: Self.patience)
            if self?.isReady == false { self?.fail() }
        }
    }

    func send(_ message: Data) {
        guard !isClosed, let length = UInt32(exactly: message.count) else { return }
        let header = withUnsafeBytes(of: length.bigEndian) { Data($0) }
        connection.batch {
            connection.send(content: header, completion: .idempotent)
            connection.send(
                content: message,
                completion: .contentProcessed { [weak self] error in
                    if error != nil { MainActor.assumeIsolated { self?.fail() } }
                })
        }
    }

    func close() {
        guard !isClosed else { return }
        isClosed = true
        let socket = connection
        socket.send(
            content: nil, contentContext: .finalMessage, isComplete: true,
            completion: .contentProcessed { _ in socket.cancel() })
        // The other end may never take what is left.
        Task {
            try? await Task.sleep(for: Self.lingering)
            socket.cancel()
        }
    }

    private func changed(to state: NWConnection.State) {
        switch state {
        case .ready:
            isReady = true
            onReady?()
            onReady = nil
            readLength()
        // A wrong code shows up as a TLS error that the connection would retry for ever.
        case .failed, .waiting(.tls): fail()
        default: break
        }
    }

    private func fail() {
        guard !isClosed else { return }
        isClosed = true
        connection.cancel()
        onClose?()
    }

    private func readLength() {
        read(4) { link, header in
            let length = header.reduce(0) { $0 << 8 | Int($1) }
            guard length > 0, length <= link.messageLimit else {
                link.fail()
                return
            }
            link.read(length) { link, message in
                link.onMessage?(message)
                link.readLength()
            }
        }
    }

    private func read(_ count: Int, then: @escaping @MainActor (NetworkLink, Data) -> Void) {
        guard !isClosed else { return }
        connection.receive(minimumIncompleteLength: count, maximumLength: count) { [weak self] data, _, _, _ in
            MainActor.assumeIsolated {
                guard let self, !self.isClosed else { return }
                if let data, data.count == count { then(self, data) } else { self.fail() }
            }
        }
    }
}

/// Waits for guests, announcing the board by name over Bonjour.
@MainActor
final class CollaborationListener {
    /// Connections still shaking hands.
    private var pending: [NetworkLink] = []
    private static let pendingLimit = 8
    private let listener: NWListener

    /// With no `name` nothing is announced; the port must be passed on some other way.
    init(code: String, name: String?) throws {
        listener = try NWListener(using: CollaborationNetwork.parameters(code: code))
        if let name { listener.service = NWListener.Service(name: name, type: CollaborationNetwork.service) }
    }

    func start(
        onReady: @escaping @MainActor (NWEndpoint.Port) -> Void,
        onLink: @escaping @MainActor (NetworkLink) -> Void, onProblem: @escaping @MainActor (String) -> Void
    ) {
        listener.stateUpdateHandler = { [weak self] state in
            MainActor.assumeIsolated {
                switch state {
                case .ready: if let port = self?.listener.port { onReady(port) }
                case .failed, .waiting:
                    onProblem("Nearby devices cannot reach this one. Check that local network access is allowed.")
                default: break
                }
            }
        }
        listener.newConnectionHandler = { [weak self] connection in
            MainActor.assumeIsolated { self?.accept(connection, onLink: onLink) }
        }
        listener.start(queue: .main)
    }

    func stop() {
        listener.cancel()
        for link in pending { link.close() }
        pending = []
    }

    private func accept(_ connection: NWConnection, onLink: @escaping @MainActor (NetworkLink) -> Void) {
        guard pending.count < Self.pendingLimit else {
            connection.cancel()
            return
        }
        let link = NetworkLink(connection)
        pending.append(link)
        link.onReady = { [weak self, weak link] in
            guard let link else { return }
            self?.pending.removeAll { $0 === link }
            onLink(link)
        }
        link.onClose = { [weak self, weak link] in self?.pending.removeAll { $0 === link } }
        link.start()
    }
}

/// A board somebody nearby is sharing.
struct NearbyBoard: Identifiable {
    let name: String
    let endpoint: NWEndpoint
    var id: String { name }
}

/// Lists the boards being shared nearby.
@MainActor
@Observable
final class CollaborationBrowser {
    private(set) var boards: [NearbyBoard] = []
    private(set) var problem: String?
    @ObservationIgnored private var browser: NWBrowser?

    func start() {
        stop()
        let parameters = NWParameters()
        parameters.includePeerToPeer = true
        let search = NWBrowser(for: .bonjour(type: CollaborationNetwork.service, domain: nil), using: parameters)
        search.stateUpdateHandler = { [weak self] state in
            MainActor.assumeIsolated {
                switch state {
                case .failed, .waiting:
                    self?.problem = "Cannot look for boards. Check that local network access is allowed in Settings."
                default: self?.problem = nil
                }
            }
        }
        search.browseResultsChangedHandler = { [weak self] results, _ in
            MainActor.assumeIsolated { self?.show(results) }
        }
        search.start(queue: .main)
        browser = search
    }

    func stop() {
        browser?.cancel()
        browser = nil
        boards = []
    }

    private func show(_ results: Set<NWBrowser.Result>) {
        boards = results.compactMap { result in
            guard case .service(let name, _, _, _) = result.endpoint else { return nil }
            return NearbyBoard(name: name, endpoint: result.endpoint)
        }
        .sorted { $0.name < $1.name }
    }
}
