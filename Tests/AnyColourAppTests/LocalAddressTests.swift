import AnyColourCore
import Network
import Testing

@testable import AnyColourUI

/// Which of a device's addresses are shown to be typed, and in what order.
struct LocalAddressTests {
    private func found(_ interface: String, _ text: String) throws -> InterfaceAddress {
        InterfaceAddress(interface: interface, host: try HostAddress(text + ":1").host)
    }

    private func shown(
        _ found: [InterfaceAddress], known: [(name: String, type: NWInterface.InterfaceType)]
    ) -> [String] {
        LocalAddress.list(found, known: known).map { "\($0.network) \($0.host)" }
    }

    @Test func theNetworkPeopleAreMostLikelyOnComesFirstAndAPrivateOneLast() throws {
        let all = [
            try found("utun4", "100.96.0.2"), try found("utun4", "[fe80::7]"), try found("utun4", "[fd7a::2]"),
            try found("bridge100", "192.168.64.1"), try found("en5", "[fe80::5]"),
            try found("en7", "10.0.0.7"), try found("en0", "[fe80::9]"), try found("en0", "192.168.1.20"),
        ]
        // A VPN that takes all traffic is what the system prefers, but few others are on it.
        let known: [(name: String, type: NWInterface.InterfaceType)] = [
            ("utun4", .other), ("en0", .wifi), ("en7", .wiredEthernet),
        ]
        #expect(
            shown(all, known: known) == [
                "Wi-Fi 192.168.1.20", "Wi-Fi [fe80::9]", "Ethernet 10.0.0.7", "Another network 192.168.64.1",
                "Private network (VPN) 100.96.0.2", "Private network (VPN) [fd7a::2]",
            ])
    }

    @Test func aLinkLocalAddressIsBetterThanNone() throws {
        let cable = [try found("en4", "[fe80::4]"), try found("en4", "169.254.7.7")]
        #expect(
            shown(cable, known: [("en4", .wiredEthernet)]) == ["Ethernet 169.254.7.7", "Ethernet [fe80::4]"])
        #expect(shown([try found("utun0", "[fe80::3]")], known: []).isEmpty)
        #expect(shown([], known: []).isEmpty)
    }

    @Test func aLinkLocalAddressFromElsewhereIsLookedForOnTheNetworkInUse() throws {
        let all = [
            try found("utun0", "[fe80::3]"), try found("en4", "[fe80::4]"), try found("en0", "[fe80::9]"),
            try found("en0", "192.168.1.20"),
        ]
        #expect(InterfaceAddress.likelyLink(among: all) == "en0")
        #expect(InterfaceAddress.likelyLink(among: Array(all.prefix(2))) == "en4")
        #expect(InterfaceAddress.likelyLink(among: Array(all.prefix(1))) == nil)
    }

    /// Whatever networks the machine running this is on.
    @Test func noneOfThisDevicesOwnAddressesIsOnTheInternet() throws {
        for one in InterfaceAddress.all() {
            #expect(one.host.isPrivate && one.interface != "lo0")
            #expect(try HostAddress(HostAddress(host: one.host, port: 52_000).description).host == one.host)
        }
    }
}
