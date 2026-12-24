import AnyColourCore
import CoreText
import Foundation

/// Lines are broken with the same typesetter as the screen, because SVG does not wrap text itself.
extension SVGWriter {
    private static let textInset = 8.0

    private struct Line {
        var words: String
        var ascent: Double
        var height: Double
    }

    mutating func text(_ string: String, _ style: TextStyle, in frame: Rect, centred: Bool) {
        text(string, style, nil, in: frame, centred: centred)
    }

    mutating func text(
        _ string: String, _ style: TextStyle, _ formatting: TextFormatting?, in frame: Rect, centred: Bool
    ) {
        if TextLayout.isNeeded(for: style, formatting) {
            formatted(RichText(string, style: style, formatting: formatting), in: frame, centred: centred)
            return
        }
        let box = frame.insetBy(Self.textInset)
        guard !string.isEmpty, box.width > 0, box.height > 0 else { return }
        let lines = Self.lines(string, style, in: box)
        guard !lines.isEmpty else { return }
        let (x, anchor) =
            switch style.alignment {
            case .leading: (box.minX, "start")
            case .center: (box.midX, "middle")
            case .trailing: (box.maxX, "end")
            }
        var top = box.minY
        if centred { top += max(0, box.height - lines.reduce(0) { $0 + $1.height }) / 2 }
        body += "<text\(Self.attributes(style)) text-anchor=\"\(anchor)\" xml:space=\"preserve\">"
        for line in lines {
            if !line.words.isEmpty {
                body += "<tspan x=\"\(Self.number(x))\" y=\"\(Self.number(top + line.ascent))\">"
                body += "\(Self.escape(line.words))</tspan>"
            }
            top += line.height
        }
        body += "</text>"
    }

    static func attributes(_ style: TextStyle) -> String {
        let family = style.font.map { "'\(escape($0))', " } ?? ""
        var result = " font-family=\"\(family)-apple-system, Helvetica, Arial, sans-serif\""
        result += " font-size=\"\(number(style.size))\"\(paint("fill", style.color))"
        if style.bold { result += " font-weight=\"bold\"" }
        if style.italic { result += " font-style=\"italic\"" }
        let decorations = [
            style.underline == true ? "underline" : nil, style.strikethrough == true ? "line-through" : nil,
        ].compactMap(\.self)
        if !decorations.isEmpty { result += " text-decoration=\"\(decorations.joined(separator: " "))\"" }
        return result
    }

    /// The lines that fit in the box; like the screen, the rest is cut off.
    private static func lines(_ string: String, _ style: TextStyle, in box: Rect) -> [Line] {
        let attributed = BoardRenderer.attributed(string, style)
        let typesetter = CTTypesetterCreateWithAttributedString(attributed)
        // Includes the list markers. The typesetter counts in UTF-16.
        let shown = attributed.string.utf16
        let length = shown.count
        var result: [Line] = []
        var start = 0
        var index = shown.startIndex
        var used = 0.0
        while start < length {
            let count = max(1, CTTypesetterSuggestLineBreak(typesetter, start, box.width))
            let line = CTTypesetterCreateLine(typesetter, CFRange(location: start, length: count))
            var ascent: CGFloat = 0
            var descent: CGFloat = 0
            var leading: CGFloat = 0
            _ = CTLineGetTypographicBounds(line, &ascent, &descent, &leading)
            let height = ascent + descent + leading
            used += height
            guard used <= box.height + 1 else { break }
            let end = shown.index(index, offsetBy: count, limitedBy: shown.endIndex) ?? shown.endIndex
            var words = String(Substring(shown[index..<end]))
            while words.last?.isWhitespace == true { words.removeLast() }
            result.append(Line(words: words, ascent: ascent, height: height))
            (start, index) = (start + count, end)
        }
        return result
    }
}
