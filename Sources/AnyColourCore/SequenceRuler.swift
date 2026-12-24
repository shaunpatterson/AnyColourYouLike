import Foundation

/// How much room words need, worked out from their letters. Only drawing knows exactly, so this is a little more.
enum SequenceRuler {
    static func width(_ line: some StringProtocol, _ style: TextStyle) -> Double {
        line.unicodeScalars.reduce(0) { $0 + share(of: $1) } * style.size * (style.bold ? 1.06 : 1)
    }

    /// The widest line, as the words are written.
    static func natural(_ words: String, _ style: TextStyle) -> Double {
        words.split(whereSeparator: \.isNewline).map { width($0, style) }.max() ?? 0
    }

    /// The lines that words are broken into, and the width of the widest.
    static func wrapped(
        _ words: String, _ style: TextStyle, in room: Double
    ) -> (count: Int, width: Double) {
        var (count, widest) = (0, 0.0)
        let space = width(" ", style)
        for line in words.split(omittingEmptySubsequences: false, whereSeparator: \.isNewline) {
            var used = 0.0
            count += 1
            for word in line.split(separator: " ") {
                let need = width(word, style)
                if used > 0, used + space + need > room {
                    widest = max(widest, used)
                    (count, used) = (count + 1, 0)
                }
                used += (used > 0 ? space : 0) + need
                if used > room {
                    // A long word is broken wherever the line ends.
                    count += Int(used / room)
                    (widest, used) = (room, used.truncatingRemainder(dividingBy: room))
                }
            }
            widest = max(widest, used)
        }
        return (count, min(widest, room))
    }

    private static let narrow = Set("ijltf.,:;'!|I()[]/\\ -r".unicodeScalars)
    private static let wide = Set("mwMW@%&".unicodeScalars)

    /// How wide a letter is, as a share of the font size.
    private static func share(of scalar: Unicode.Scalar) -> Double {
        if narrow.contains(scalar) { return 0.4 }
        if wide.contains(scalar) { return 1 }
        if !scalar.isASCII { return scalar.value < 0x0530 ? 0.75 : 1.4 }
        return scalar.properties.isUppercase ? 0.76 : 0.64
    }
}
