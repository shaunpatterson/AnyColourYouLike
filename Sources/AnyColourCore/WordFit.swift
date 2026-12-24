import Foundation

/// How much room words take, without asking for a font: every device must get the same answer, whatever it has.
package enum WordFit {
    /// On each side of text in a shape.
    private static let margin = 8.0
    private static let lineHeight = 1.25
    /// More than this is a text, and no name.
    private static let longest = 300

    package static func width(of words: some StringProtocol, size: Double) -> Double {
        width(of: words, size: size, bold: false)
    }

    private static func width(of words: some StringProtocol, size: Double, bold: Bool) -> Double {
        words.reduce(0) { $0 + width(of: $1) } * size * (bold ? 1.08 : 1)
    }

    private static func width(of letter: Character) -> Double {
        guard letter.isASCII else { return letter.unicodeScalars.contains { $0.value >= 0x2E80 } ? 1.05 : 0.6 }
        if "ijltfrI.,:;'|!()[] ".contains(letter) { return 0.32 }
        if "mwMW@%".contains(letter) { return 0.9 }
        return letter.isUppercase || letter.isNumber ? 0.68 : 0.56
    }

    /// The least diameter of a circle that all the words fit in, broken between them as the system does.
    static func diameter(for words: String, _ style: TextStyle, atLeast least: Double) -> Double {
        let paragraphs = words.prefix(longest).split(separator: "\n", omittingEmptySubsequences: false).map { line in
            line.split(separator: " ").map { width(of: $0, size: style.size, bold: style.bold) }
        }
        let space = width(of: " ", size: style.size, bold: style.bold)
        var size = least
        while size < 3 * least, !fits(paragraphs, space: space, lineHeight: style.size * lineHeight, in: size) {
            size += 10
        }
        return size
    }

    private static func fits(
        _ paragraphs: [[Double]], space: Double, lineHeight: Double, in diameter: Double
    ) -> Bool {
        let room = diameter - 2 * margin
        var lines: [Double] = []
        for words in paragraphs {
            var line = 0.0
            for word in words {
                if word > room { return false }
                let longer = line == 0 ? word : line + space + word
                if longer > room {
                    lines.append(line)
                    line = word
                } else {
                    line = longer
                }
            }
            lines.append(line)
        }
        let (radius, top) = (diameter / 2 - margin / 2, -Double(lines.count) * lineHeight / 2)
        return lines.enumerated().allSatisfy { i, width in
            let y = max(abs(top + Double(i) * lineHeight), abs(top + Double(i + 1) * lineHeight)) * 0.9
            return y < radius && width / 2 <= (radius * radius - y * y).squareRoot()
        }
    }
}
