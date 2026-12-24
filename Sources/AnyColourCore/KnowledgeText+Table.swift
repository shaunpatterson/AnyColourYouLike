import Foundation

/// Three parts between tabs, commas or semicolons, as a spreadsheet writes them.
struct TableRow {
    typealias Name = KnowledgeText.Name

    let cells: [Name]

    /// `nil` for a line that is something else.
    init?(_ line: Substring) throws(KnowledgeProblem) {
        if Self.split(line, at: "\t").count > 1 {
            var parts = Self.split(line, at: "\t")
            while parts.count > 3, parts.last?.allSatisfy(\.isWhitespace) == true { parts.removeLast() }
            guard parts.count >= 3 else { return nil }
            cells = parts.map(Self.cell)
            return
        }
        let pieces = try LineScanner.pieces(of: line)
        guard !pieces.contains(where: \.isSureMark) else { return nil }
        let commas = pieces.split(separator: .comma, omittingEmptySubsequences: false).map(Array.init)
        if commas.count == 3 {
            cells = commas.map { Name($0) ?? Name("") }
            return
        }
        let parts = Self.split(line, at: ";")
        guard commas.count == 1, parts.count == 3 else { return nil }
        cells = parts.map(Self.cell)
    }

    /// What is between the marks, but for those in quotes.
    private static func split(_ line: Substring, at mark: Character) -> [String] {
        var (parts, isQuoted) = ([""], false)
        for letter in line {
            if letter == "\"" { isQuoted.toggle() }
            if letter == mark, !isQuoted { parts.append("") } else { parts[parts.count - 1].append(letter) }
        }
        return parts
    }

    private static func cell(_ text: String) -> Name {
        guard text.contains("\"") else { return Name([.words(text)]) ?? Name("") }
        let pieces = try? LineScanner.pieces(of: Substring(text))
        return pieces.flatMap { Name($0) } ?? Name("")
    }
}

extension KnowledgeText.Name {
    /// The name that is written between two arrows or commas. `nil` when nothing is.
    init?(_ pieces: [LineScanner.Piece]) {
        var (words, isQuoted, rest) = ("", false, "")
        for piece in pieces {
            switch piece {
            case .quoted(let text) where !isQuoted && rest.allSatisfy(\.isWhitespace):
                (words, isQuoted, rest) = (text, true, "")
            case .quoted(let text): rest += "“\(text)”"
            case .words(let text): rest += text
            case .comma: rest += ","
            case .mark(let mark): rest += mark.text
            }
        }
        let trimmed = rest.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        guard isQuoted || !trimmed.isEmpty else { return nil }
        guard let hash = trimmed.lastIndex(of: "#"), Self.isTag(trimmed[trimmed.index(after: hash)...]),
            hash == trimmed.startIndex ? isQuoted : trimmed[trimmed.index(before: hash)] != " "
        else {
            self.init(isQuoted ? words + (trimmed.isEmpty ? "" : " \(trimmed)") : trimmed)
            return
        }
        self.init(isQuoted ? words : String(trimmed[..<hash]), String(trimmed[trimmed.index(after: hash)...]))
    }

    private static func isTag(_ text: Substring) -> Bool {
        !text.isEmpty && text.allSatisfy { $0.isLetter || $0.isNumber || $0 == "_" }
    }
}
