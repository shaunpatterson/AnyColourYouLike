import Foundation

/// Tidies what goes into and comes out of a language model.
enum AssistantText {
    /// Answers models give for "nothing".
    private static let blanks: Set = ["none", "n/a", "na", "null", "nil", "unknown", "not specified", "unassigned"]

    static func isReadable(_ text: String) -> Bool { text.contains { $0.isLetter || $0.isNumber } }

    /// One line of plain text without list markers, emphasis or surrounding quotes, at most `limit` long.
    /// `nil` when nothing readable is left.
    static func line(_ raw: String, limit: Int) -> String? {
        var text = raw.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        while let marker = text.prefixMatch(of: /(?:[-*•‣·]|\d{1,2}[.)]|\[[ xX]?\]|#{1,6}) +/) {
            text.removeSubrange(marker.range)
        }
        text = unquoted(text.replacing("**", with: ""))
        guard isReadable(text) else { return nil }
        return text.count > limit ? text.prefix(limit - 1) + "…" : text
    }

    /// Like `line`, but words meaning "nothing" give an empty string.
    static func detail(_ raw: String, limit: Int) -> String {
        guard let text = line(raw, limit: limit), !blanks.contains(text.lowercased()) else { return "" }
        return text
    }

    /// The readable lines, without repeats, at most `count` of them.
    static func lines(_ raw: [String], limit: Int, count: Int) -> [String] {
        // Not a lazy chain: it may be walked twice, and remembering what was seen would then drop everything.
        var seen: Set<String> = []
        let clean = raw.compactMap { line($0, limit: limit) }.filter { seen.insert($0.lowercased()).inserted }
        return Array(clean.prefix(count))
    }

    static func unquoted(_ text: String) -> String {
        for (open, close) in [("\"", "\""), ("“", "”")] {
            guard text.count > 1, text.hasPrefix(open), text.hasSuffix(close) else { continue }
            let inner = text.dropFirst().dropLast()
            if !inner.contains(open), !inner.contains(close) { return String(inner) }
        }
        return text
    }

    /// Packs lines into pieces of at most `limit` characters, breaking any line that is itself too long.
    static func chunks(_ lines: [String], limit: Int) -> [String] {
        var chunks: [String] = []
        var current = ""
        for piece in lines.flatMap({ split($0, limit: limit) }) {
            if current.isEmpty {
                current = piece
            } else if current.count + 1 + piece.count <= limit {
                current += "\n" + piece
            } else {
                chunks.append(current)
                current = piece
            }
        }
        return current.isEmpty ? chunks : chunks + [current]
    }

    /// Cuts an over-long line at spaces where it can.
    private static func split(_ line: String, limit: Int) -> [String] {
        var rest = Substring(line)
        var pieces: [String] = []
        while rest.count > limit {
            let head = rest.prefix(limit)
            let cut = head.lastIndex(where: \.isWhitespace).flatMap { $0 > head.startIndex ? $0 : nil } ?? head.endIndex
            pieces.append(String(rest[..<cut]))
            rest = rest[cut...].drop(while: \.isWhitespace)
        }
        return rest.isEmpty ? pieces : pieces + [String(rest)]
    }
}
