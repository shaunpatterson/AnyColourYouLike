import AnyColourCore
import Testing

struct HostAddressTests {
    private static let one: [UInt8] = [0xFE, 0x80] + [UInt8](repeating: 0, count: 13) + [1]

    @Test(arguments: [
        ("192.168.1.20:52000", HostAddress.Host.ipv4([192, 168, 1, 20]), 52_000),
        ("  10.0.0.1:1\n", .ipv4([10, 0, 0, 1]), 1),
        ("[fe80::1]:52000", .ipv6(one, zone: nil), 52_000),
        ("[FE80:0:0:0:0:0:0:1]:52000", .ipv6(one, zone: nil), 52_000),
        ("[fe80::1%en0]:65535", .ipv6(one, zone: "en0"), 65_535),
        ("mac.local:52000", .name("mac.local"), 52_000),
        ("Shauns-iPad:52000", .name("Shauns-iPad"), 52_000),
        ("room-4.tail1234.ts.net:52000", .name("room-4.tail1234.ts.net"), 52_000),
    ])
    func everyFormIsReadAndWrittenTheSameWay(_ text: String, _ host: HostAddress.Host, _ port: Int) throws {
        let address = try HostAddress(text)
        #expect(address.host == host)
        #expect(Int(address.port) == port)
        #expect(try HostAddress(address.description) == address)
    }

    @Test(arguments: [
        ("192.168.1.20", HostAddress.Trouble.noPort), ("192.168.1.20:", .noPort), ("[fe80::1]", .noPort),
        ("mac.local", .noPort), ("fe80::1", .noBrackets), ("fe80::1:52000", .noBrackets),
        ("fd7a:115c:a1e0::5:52000", .noBrackets),
    ])
    func whatIsNearlyRightIsPutRight(_ text: String, _ trouble: HostAddress.Trouble) {
        #expect(throws: trouble) { try HostAddress(text) }
        #expect(!trouble.words.isEmpty)
    }

    @Test(arguments: [
        "", " ", ":", ":52000", "[]:52000", "[:52000", "[fe80::1:52000", "[fe80::1]52000", "[fe80::1]]:52000",
        "[192.168.1.20]:52000", "[mac.local]:52000", "[fe80::1%]:52000", "[fe80::1%en0/..]:52000",
        "192.168.1:52000", "192.168.1.256:52000", "192.168.1.020:52000", "192.168.1.20.4:52000", "3232235796:52000",
        "0x7f.1:52000", "1.2.3.0x4:52000", "0.0.0.0:52000", "255.255.255.255:52000", "224.0.0.251:52000",
        "[::]:52000", "[ff02::fb]:52000", "192.168.1.20:0", "192.168.1.20:65536", "192.168.1.20:052000",
        "192.168.1.20:-1", "192.168.1.20:+80", "192.168.1.20:52000/x", "192.168.1.20 52000", "192.168.1.20:52 000",
        "http://mac.local", "http://mac.local:52000", "me@mac.local:52000", "mac..local:52000", "-mac.local:52000",
        "mac.local.:52000", "mäc.local:52000", "１９２.168.1.20:52000", "mac\u{0}.local:52000", "ABC234 mac.local:52000",
        String(repeating: "a", count: 64) + ":52000", String(repeating: "a.", count: 200) + "a:52000",
    ])
    func theRestIsRefused(_ text: String) {
        #expect(throws: HostAddress.Trouble.notAnAddress) { try HostAddress(text) }
    }

    @Test(arguments: [
        ("10.1.2.3", true), ("172.16.0.1", true), ("172.32.0.1", false), ("192.168.0.1", true), ("192.169.0.1", false),
        ("100.64.0.1", true), ("100.128.0.1", false), ("169.254.3.4", true), ("8.8.8.8", false), ("127.0.0.1", false),
        ("[fe80::1]", true), ("[fd00::1]", true), ("[fc00::1]", true), ("[2001:db8::1]", false), ("[::1]", false),
        ("mac.local", false),
    ])
    func addressesOnTheInternetAreToldFromTheOthers(_ text: String, _ isPrivate: Bool) throws {
        #expect(try HostAddress(text + ":80").host.isPrivate == isPrivate)
    }
}
