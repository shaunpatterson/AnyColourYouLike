import Foundation

/// Why a file from another app could not be imported at all. Single bad entries are skipped instead.
public enum InterchangeError: Error, Equatable { case unrecognised, tooLarge }

/// Bounds on what an imported file may ask for. Such files come from strangers.
enum ImportLimit {
    static let bytes = 32 << 20
    /// For formats that carry their pictures inside them.
    static let bytesWithPictures = 128 << 20
    /// One picture of such a file.
    static let pictureBytes = 20 << 20
    static let entries = 20_000
    static let coordinate = 1e7
    private static let characters = 100_000
    private static let linkBytes = 4_096
    private static let linkSchemes: Set = ["http", "https", "mailto"]

    static func check(_ data: Data, limit: Int) throws {
        guard data.count <= limit else { throw InterchangeError.tooLarge }
    }

    static func allows(_ values: Double...) -> Bool {
        values.allSatisfy { $0.isFinite && abs($0) <= coordinate }
    }

    static func text(_ string: String) -> String {
        string.utf8.count <= characters ? string : String(string.prefix(characters))
    }

    /// The address if it is safe to open from a board: a web or mail link.
    static func webLink(_ string: String) -> String? {
        guard string.utf8.count <= linkBytes, let scheme = URL(string: string)?.scheme?.lowercased(),
            linkSchemes.contains(scheme)
        else { return nil }
        return string
    }
}

/// An array entry that does not fail the whole file when it is malformed.
struct Lossy<Value: Decodable>: Decodable {
    let value: Value?

    init(from decoder: any Decoder) {
        value = try? Value(from: decoder)
    }
}

extension RGBA {
    /// `#rgb`, `#rgba`, `#rrggbb` or `#rrggbbaa`.
    init?(cssHex: String) {
        guard cssHex.hasPrefix("#") else { return nil }
        var digits = String(cssHex.dropFirst().prefix(9))
        if digits.count == 3 || digits.count == 4 { digits = String(digits.flatMap { [$0, $0] }) }
        if digits.count == 6 { digits += "ff" }
        guard digits.count == 8, digits.allSatisfy(\.isHexDigit), let value = UInt32(digits, radix: 16) else {
            return nil
        }
        func channel(_ shift: UInt32) -> Double { Double((value >> shift) & 0xff) / 255 }
        self.init(r: channel(24), g: channel(16), b: channel(8), a: channel(0))
    }

    /// `#RRGGBB`, with wide-gamut components clamped.
    var cssHex: String {
        func byte(_ c: Double) -> Int { c.isFinite ? Int((min(max(c, 0), 1) * 255).rounded()) : 0 }
        return String(format: "#%02X%02X%02X", byte(r), byte(g), byte(b))
    }
}
