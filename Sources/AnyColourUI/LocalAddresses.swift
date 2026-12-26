import AnyColourCore
import Foundation
import Network

/// One of this device's own addresses, for others to type.
struct LocalAddress: Equatable, Identifiable {
    enum Kind { case wifi, ethernet, other, vpn }

    let host: HostAddress.Host
    let kind: Kind
    var id: HostAddress.Host { host }

    var network: String {
        switch kind {
        case .wifi: "Wi-Fi"
        case .ethernet: "Ethernet"
        case .other: "Another network"
        case .vpn: "Private network (VPN)"
        }
    }
}

/// An address and the name of the interface that has it, as the system lists them.
struct InterfaceAddress: Equatable {
    let interface: String
    let host: HostAddress.Host

    /// Links between Apple's devices that others cannot use, and the cellular network, where nobody else can come in.
    private static let hidden = ["lo", "awdl", "llw", "nan", "ap", "anpi", "pdp_ip", "gif", "stf"]
    private static let tunnels = ["utun", "ipsec", "ppp", "tun", "tap", "wg", "feth", "zt"]

    private var family: String { String(interface.prefix { !$0.isNumber }) }
    var isTunnel: Bool { Self.tunnels.contains(family) }
    private var isUsable: Bool { !Self.hidden.contains(family) && host.isPrivate }

    /// Every address of this device that others may be able to reach, but none on the internet: a board is for the
    /// people nearby, and its address should not invite anyone to open a router for it.
    static func all() -> [Self] {
        var first: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&first) == 0 else { return [] }
        defer { freeifaddrs(first) }
        return sequence(first: first) { $0?.pointee.ifa_next }.compactMap { place in
            guard let entry = place?.pointee, Int32(bitPattern: entry.ifa_flags) & IFF_UP != 0,
                let found = entry.ifa_addr.flatMap(host)
            else { return nil }
            return Self(interface: String(cString: entry.ifa_name), host: found)
        }
        .filter(\.isUsable)
    }

    private static func host(at address: UnsafeMutablePointer<sockaddr>) -> HostAddress.Host? {
        let raw = UnsafeRawPointer(address)
        switch Int32(address.pointee.sa_family) {
        case AF_INET:
            return withUnsafeBytes(of: raw.loadUnaligned(as: sockaddr_in.self).sin_addr) { .ipv4(Array($0)) }
        case AF_INET6:
            var bytes = withUnsafeBytes(of: raw.loadUnaligned(as: sockaddr_in6.self).sin6_addr) { Array($0) }
            // The system may keep the number of the interface in here.
            if HostAddress.Host.ipv6(bytes, zone: nil).isLinkLocal { (bytes[2], bytes[3]) = (0, 0) }
            return .ipv6(bytes, zone: nil)
        default: return nil
        }
    }

    /// Where a link-local address that came without its interface is most likely to be meant.
    static func likelyLink(among all: [Self]) -> String? {
        let links = all.filter { $0.host.isLinkLocal && $0.host.isIPv6 && !$0.isTunnel }.map(\.interface)
        return links.first { link in all.contains { $0.interface == link && !$0.host.isIPv6 } } ?? links.first
    }
}

extension LocalAddress {
    /// The addresses to show, likeliest first: the networks the system prefers, then any others, then private ones.
    static func list(_ found: [InterfaceAddress], known: [(name: String, type: NWInterface.InterfaceType)]) -> [Self] {
        let preferred = known.filter { $0.type == .wifi || $0.type == .wiredEthernet }
        var names: [String] = []
        for one in found where !names.contains(one.interface) { names.append(one.interface) }
        let ranked = names.compactMap { name -> (rank: Int, addresses: [Self])? in
            let own = found.filter { $0.interface == name }
            guard let one = own.first else { return nil }
            let place = preferred.firstIndex { $0.name == name }
            let kind: Kind =
                one.isTunnel ? .vpn : place.map { preferred[$0].type == .wifi ? .wifi : .ethernet } ?? .other
            let rank = one.isTunnel ? .max : place ?? preferred.count
            return (rank, best(of: own.map(\.host), isTunnel: one.isTunnel).map { Self(host: $0, kind: kind) })
        }
        let kept = ranked.filter { !$0.addresses.allSatisfy(\.host.isLinkLocal) }
        // Unused ports have link-local addresses too, which matter only when there is nothing else.
        return (kept.isEmpty ? ranked : kept).enumerated()
            .sorted { ($0.element.rank, $0.offset) < ($1.element.rank, $1.offset) }
            .flatMap(\.element.addresses)
    }

    /// One of each kind is enough of an interface that may have many.
    private static func best(of hosts: [HostAddress.Host], isTunnel: Bool) -> [HostAddress.Host] {
        let (new, old) = (hosts.filter(\.isIPv6), hosts.filter { !$0.isIPv6 })
        // Nothing in a tunnel answers to a link-local address.
        let lasting = new.first { !$0.isLinkLocal } ?? (isTunnel ? nil : new.first)
        return [old.first { !$0.isLinkLocal } ?? old.first, lasting].compactMap(\.self)
    }
}

extension HostAddress.Host {
    var isIPv6: Bool { if case .ipv6 = self { true } else { false } }
}

extension HostAddress {
    /// Where to connect to.
    package var endpoint: NWEndpoint? {
        guard let port = NWEndpoint.Port(rawValue: port), let host = networkHost else { return nil }
        return .hostPort(host: host, port: port)
    }

    private var networkHost: NWEndpoint.Host? {
        switch host {
        case .name(let name): return .name(name, nil)
        case .ipv4(let bytes): return IPv4Address(Data(bytes)).map { .ipv4($0) }
        case .ipv6(let bytes, let zone):
            guard let plain = IPv6Address(Data(bytes)) else { return nil }
            guard host.isLinkLocal else { return .ipv6(plain) }
            // The interface that was copied along may not exist here.
            let links = [zone, InterfaceAddress.likelyLink(among: InterfaceAddress.all())].compactMap(\.self)
            return .ipv6(links.lazy.compactMap { IPv6Address("\(plain)%\($0)") }.first ?? plain)
        }
    }
}

/// This device's own addresses, kept up to date while they are shown.
@MainActor
@Observable
final class LocalAddresses {
    private(set) var all: [LocalAddress] = []
    @ObservationIgnored private var monitor: NWPathMonitor?

    func start() {
        stop()
        let watch = NWPathMonitor()
        watch.pathUpdateHandler = { [weak self] path in
            MainActor.assumeIsolated {
                self?.all = LocalAddress.list(
                    InterfaceAddress.all(), known: path.availableInterfaces.map { ($0.name, $0.type) })
            }
        }
        watch.start(queue: .main)
        monitor = watch
    }

    func stop() {
        monitor?.cancel()
        monitor = nil
    }
}
