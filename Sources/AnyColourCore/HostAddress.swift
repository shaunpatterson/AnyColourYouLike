import Foundation

/// Where a board is shared, as people read it out, type it and copy it: `192.168.1.20:52000`, `[fe80::1]:52000` or
/// `mac.local:52000`. It may have come from anywhere, so nothing but these forms is taken.
public struct HostAddress: Equatable, Sendable, CustomStringConvertible {
    public enum Host: Equatable, Hashable, Sendable {
        case name(String)
        case ipv4([UInt8])
        /// With the interface that may follow a `%`. It means something only on the device where it was looked up.
        case ipv6([UInt8], zone: String?)
    }

    public enum Trouble: Error, Equatable, Sendable {
        case noPort, noBrackets, notAnAddress

        public var words: String {
            switch self {
            case .noPort: "The number after the colon is missing. An address looks like 192.168.1.20:52000."
            case .noBrackets:
                "Put square brackets around the part before the last colon, as in [fe80::1]:52000."
            case .notAnAddress: "This is not an address. One looks like 192.168.1.20:52000."
            }
        }
    }

    /// The longest name there can be, and room for the port.
    private static let longest = 260

    public let host: Host
    public let port: UInt16

    public init(host: Host, port: UInt16) { (self.host, self.port) = (host, port) }

    public init(_ typed: String) throws(Trouble) {
        let text = typed.trimmingCharacters(in: .whitespacesAndNewlines)
        guard text.utf8.count <= Self.longest, text.utf8.allSatisfy({ (33...126).contains($0) }) else {
            throw .notAnAddress
        }
        let (name, number) = try Self.split(text)
        guard let place = Host(name) else { throw .notAnAddress }
        guard let number, !number.isEmpty else { throw .noPort }
        guard let door = Self.port(number) else { throw .notAnAddress }
        self.init(host: place, port: door)
    }

    public var description: String { "\(host):\(port)" }

    /// The part before the last colon, and what comes after it if there is one.
    private static func split(_ text: String) throws(Trouble) -> (Substring, Substring?) {
        if text.first == "[" {
            guard let end = text.firstIndex(of: "]") else { throw .notAnAddress }
            let rest = text[text.index(after: end)...]
            guard rest.isEmpty || rest.first == ":" else { throw .notAnAddress }
            return (text[...end], rest.isEmpty ? nil : rest.dropFirst())
        }
        guard let colon = text.lastIndex(of: ":") else { return (text[...], nil) }
        let name = text[..<colon]
        if name.contains(":") {
            let isBare = Host("[\(text)]") != nil || Host("[\(name)]") != nil
            throw isBare ? .noBrackets : .notAnAddress
        }
        return (name, text[text.index(after: colon)...])
    }

    private static func port(_ text: Substring) -> UInt16? {
        guard text.first != "0", text.utf8.allSatisfy(\.isDigit) else { return nil }
        return UInt16(text)
    }
}

extension HostAddress.Host: CustomStringConvertible {
    /// Reads a name, four numbers, or an IPv6 address in square brackets.
    init?(_ text: some StringProtocol) {
        if text.first == "[", text.last == "]" {
            guard let host = Self.ipv6(text.dropFirst().dropLast()) else { return nil }
            self = host
            return
        }
        let labels = text.split(separator: ".", omittingEmptySubsequences: false)
        // As browsers have it: what ends in a number is meant to be an IPv4 address, not a name.
        if let last = labels.last, last.utf8.allSatisfy(\.isDigit) || last.lowercased().hasPrefix("0x") {
            guard let bytes = Self.ipv4(labels) else { return nil }
            self = .ipv4(bytes)
            return
        }
        guard text.utf8.count <= 253, labels.allSatisfy(Self.isLabel) else { return nil }
        self = .name(String(text))
    }

    private static func ipv4(_ parts: [some StringProtocol]) -> [UInt8]? {
        let bytes = parts.compactMap { part in
            // Some programs read a number that starts with a zero as octal.
            part.utf8.allSatisfy(\.isDigit) && (part.count == 1 || part.first != "0") ? UInt8(part) : nil
        }
        // Neither "any address" nor one that stands for many devices.
        guard parts.count == 4, bytes.count == 4, (1..<224).contains(bytes[0]) else { return nil }
        return bytes
    }

    private static func ipv6(_ text: some StringProtocol) -> Self? {
        let parts = text.split(separator: "%", maxSplits: 1, omittingEmptySubsequences: false)
        var bytes = [UInt8](repeating: 0, count: 16)
        guard let address = parts.first, inet_pton(AF_INET6, String(address), &bytes) == 1,
            bytes[0] != 0xFF, bytes.contains(where: { $0 != 0 })
        else { return nil }
        guard parts.count == 2 else { return .ipv6(bytes, zone: nil) }
        let zone = String(parts[1])
        guard (1...15).contains(zone.utf8.count), zone.utf8.allSatisfy(\.isLetterOrDigit) else { return nil }
        return .ipv6(bytes, zone: zone)
    }

    private static func isLabel(_ text: some StringProtocol) -> Bool {
        (1...63).contains(text.utf8.count) && text.first != "-" && text.last != "-"
            && text.utf8.allSatisfy { $0.isLetterOrDigit || $0 == UInt8(ascii: "-") || $0 == UInt8(ascii: "_") }
    }

    public var description: String {
        switch self {
        case .name(let name): return name
        case .ipv4(let bytes): return bytes.map(String.init).joined(separator: ".")
        case .ipv6(let bytes, let zone):
            var text = [CChar](repeating: 0, count: Int(INET6_ADDRSTRLEN))
            guard inet_ntop(AF_INET6, bytes, &text, socklen_t(text.count)) != nil else { return "" }
            let address = String(bytes: text.prefix { $0 != 0 }.map(UInt8.init(bitPattern:)), encoding: .utf8) ?? ""
            return "[\(address)\(zone.map { "%\($0)" } ?? "")]"
        }
    }

    /// Whether it is good only on the very network the device is on, which IPv6 wants to be told.
    public var isLinkLocal: Bool {
        switch self {
        case .name: false
        case .ipv4(let bytes): bytes[0] == 169 && bytes[1] == 254
        case .ipv6(let bytes, _): bytes[0] == 0xFE && bytes[1] & 0xC0 == 0x80
        }
    }

    /// Whether it belongs to a local or private network. The internet does not carry anything to such an address.
    public var isPrivate: Bool {
        switch self {
        case .name: return false
        case .ipv6(let bytes, _): return isLinkLocal || bytes[0] & 0xFE == 0xFC
        case .ipv4(let bytes):
            return switch (bytes[0], bytes[1]) {
            // The third is for networks behind a provider's router, and Tailscale's.
            case (10, _), (172, 16...31), (100, 64...127), (192, 168), (169, 254): true
            default: false
            }
        }
    }
}

private extension UInt8 {
    var isDigit: Bool { (UInt8(ascii: "0")...UInt8(ascii: "9")).contains(self) }
    var isLetterOrDigit: Bool { isDigit || (UInt8(ascii: "a")...UInt8(ascii: "z")).contains(self | 0x20) }
}
