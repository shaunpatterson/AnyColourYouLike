import Foundation

/// Finds the arrows and commas in one line of a knowledge map. Forgiving about how an arrow is written, as nobody
/// remembers, and as keyboards turn two dashes into one long one.
enum LineScanner {
    enum Family: Equatable { case plain, dashed, strong, accent }

    /// A run of dashes, dots or the like, perhaps with a head at either end.
    struct Mark: Equatable {
        var text = ""
        var family = Family.plain
        /// How many dashes; a long one counts as two.
        var length = 0
        var startArrow = false
        var endArrow = false
        /// Whether there is space, or the end of the line, on that side.
        var hasSpaceBefore = false
        var hasSpaceAfter = false

        var hasHead: Bool { startArrow || endArrow }
        /// A single dash may just as well be a dash.
        var isWeak: Bool { !hasHead && length < 2 }
    }

    enum Piece: Equatable {
        case words(String), quoted(String), comma
        case mark(Mark)

        var isMark: Bool { if case .mark = self { true } else { false } }
        var isSureMark: Bool { if case .mark(let mark) = self { !mark.isWeak } else { false } }
    }

    /// What one arrow, with its label, says.
    struct Link: Equatable {
        var kind: LineKind
        var label = ""
        var startArrow: Bool
        var endArrow: Bool
    }

    /// `ends` has one more than `marks`.
    struct Links {
        var ends: [[Piece]] = [[]]
        var marks: [Link] = []
    }

    private static let glyphs: [Character: Mark] = {
        var known: [Character: Mark] = [:]
        for letter in "→➔➜➝⟶⭢" { known[letter] = Mark(length: 1, endArrow: true) }
        for letter in "⇒⟹" { known[letter] = Mark(family: .strong, length: 1, endArrow: true) }
        for letter in "⇢⤏" { known[letter] = Mark(family: .dashed, length: 2, endArrow: true) }
        for letter in "←⟵" { known[letter] = Mark(length: 1, startArrow: true) }
        for letter in "↔⟷" { known[letter] = Mark(length: 1, startArrow: true, endArrow: true) }
        return known
    }()

    // MARK: Pieces

    static func pieces(of line: Substring) throws(KnowledgeProblem) -> [Piece] {
        let letters = Array(line)
        var (pieces, words, i) = ([Piece](), "", 0)
        func flush() {
            if !words.isEmpty { pieces.append(.words(words)) }
            words = ""
        }
        while i < letters.count {
            let letter = letters[i]
            if "\"“".contains(letter), words.allSatisfy(\.isWhitespace) {
                let (text, next) = try quoted(letters, from: i + 1, until: letter == "\"" ? "\"" : "”")
                words = ""
                pieces.append(.quoted(text))
                i = next
            } else if ",，、".contains(letter) {
                flush()
                pieces.append(.comma)
                i += 1
            } else if let mark = mark(in: letters, at: i) {
                flush()
                pieces.append(.mark(mark))
                i += mark.text.count
            } else {
                words.append(letter)
                i += 1
            }
        }
        flush()
        return pieces
    }

    /// Two quotation marks in a row stand for one, as in a spreadsheet.
    private static func quoted(_ letters: [Character], from start: Int, until end: Character) throws(KnowledgeProblem)
        -> (
            String, Int
        )
    {
        var (text, i) = ("", start)
        while i < letters.count {
            if letters[i] == end {
                guard i + 1 < letters.count, letters[i + 1] == end else { return (text, i + 1) }
                i += 1
            }
            text.append(letters[i])
            i += 1
        }
        throw KnowledgeProblem("There is no quotation mark to end the name.")
    }

    private static func mark(in letters: [Character], at start: Int) -> Mark? {
        var (mark, i) = (Mark(), start)
        if letters[i] == "<" {
            mark.startArrow = true
            i += 1
        }
        while i < letters.count, let length = add(letters[i], to: &mark.family) {
            mark.length += length
            i += 1
        }
        if i < letters.count {
            if letters[i] == ">", mark.length > 0 {
                mark.endArrow = true
                while i < letters.count, letters[i] == ">" { i += 1 }
            } else if let glyph = glyphs[letters[i]] {
                if glyph.family != .plain { mark.family = glyph.family }
                mark.length += glyph.length
                (mark.startArrow, mark.endArrow) = (
                    mark.startArrow || glyph.startArrow, mark.endArrow || glyph.endArrow
                )
                i += 1
            }
        }
        guard mark.length > 0 else { return nil }
        mark.text = String(letters[start..<i])
        mark.hasSpaceBefore = start == 0 || letters[start - 1].isWhitespace
        mark.hasSpaceAfter = i == letters.count || letters[i].isWhitespace
        return mark.isMeant ? mark : nil
    }

    /// How much longer the letter makes a mark, or `nil` if it ends it.
    private static func add(_ letter: Character, to family: inout Family) -> Int? {
        switch letter {
        case "-", "‐", "‑", "–", "−": return 1
        case "—", "―": return 2
        case ".", "·": family = .dashed
        case "…":
            family = .dashed
            return 3
        case "=": family = .strong
        case "~": family = .accent
        default: return nil
        }
        return 1
    }

    // MARK: Links

    /// Pairs the marks before and after a label, and takes for words what only looks like an arrow.
    static func links(in pieces: [Piece]) -> Links {
        var (links, i) = (Links(), 0)
        while i < pieces.count {
            guard case .mark(let mark) = pieces[i] else {
                links.ends[links.ends.count - 1].append(pieces[i])
                i += 1
                continue
            }
            if mark.opensLabel, !mark.isWeak || KnowledgeText.Name(links.ends[links.ends.count - 1]) != nil,
                let end = closing(mark, at: i, in: pieces), case .mark(let close) = pieces[end]
            {
                links.marks.append(
                    link(mark, close, label: words(of: pieces[(i + 1)..<end])))
                links.ends.append([])
                i = end + 1
            } else if mark.joins {
                var made = link(mark, nil, label: "")
                i += 1
                if i < pieces.count, let (label, rest) = barred(pieces[i]) {
                    made.label = label
                    links.ends.append(rest.isEmpty ? [] : [.words(rest)])
                    i += 1
                } else {
                    links.ends.append([])
                }
                links.marks.append(made)
            } else {
                links.ends[links.ends.count - 1].append(.words(mark.text))
                i += 1
            }
        }
        return links
    }

    /// What is written there, as one line. A `#` means nothing in a label.
    private static func words(of pieces: ArraySlice<Piece>) -> String {
        let text = pieces.map { piece in
            switch piece {
            case .words(let text), .quoted(let text): text
            case .comma: ","
            case .mark(let mark): mark.text
            }
        }
        return text.joined().split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }

    /// The mark after the label that this one opens.
    private static func closing(_ open: Mark, at start: Int, in pieces: [Piece]) -> Int? {
        var hasWords = false
        for i in (start + 1)..<max(start + 1, pieces.count) {
            guard case .mark(let mark) = pieces[i] else {
                if case .words(let text) = pieces[i], text.allSatisfy(\.isWhitespace) { continue }
                hasWords = true
                continue
            }
            let isAlike = mark.family == open.family || (mark.hasHead && !open.isWeak)
            // A dash inside a word of the label.
            if mark.isWeak, !mark.hasSpaceAfter { continue }
            return hasWords && isAlike ? i : nil
        }
        return nil
    }

    private static func link(_ open: Mark, _ close: Mark?, label: String) -> Link {
        let marks = [open] + (close.map { [$0] } ?? [])
        let hasHead = marks.contains(where: \.hasHead)
        let family = marks.map(\.family).first { $0 != .plain } ?? .plain
        let length = marks.map(\.length).max() ?? 1
        let kind: LineKind =
            switch family {
            case .strong: .strong
            case .accent: .accent
            case .dashed: .dashed
            // Two dashes without a head look like what they make.
            case .plain: !hasHead && length == 2 ? .dashed : .solid
            }
        return Link(
            kind: kind, label: label, startArrow: marks.contains(where: \.startArrow),
            endArrow: marks.contains(where: \.endArrow))
    }

    /// `A -->|label| B`, as in Mermaid.
    private static func barred(_ piece: Piece) -> (label: String, rest: String)? {
        guard case .words(let text) = piece else { return nil }
        let start = text.drop(while: \.isWhitespace)
        guard start.first == "|", let end = start.dropFirst().firstIndex(of: "|") else { return nil }
        let label = start[start.index(after: start.startIndex)..<end].split(whereSeparator: \.isWhitespace)
            .joined(separator: " ")
        return (label, String(start[start.index(after: end)...]))
    }
}

private extension LineScanner.Mark {
    /// Whether anybody would write it for anything but a line.
    var isMeant: Bool {
        if hasHead { return family != .dashed || length > 1 }
        switch family {
        case .plain: return length > 1 || hasSpaceBefore || hasSpaceAfter
        // "Wait..." is words.
        case .dashed: return length > 1 && (hasSpaceBefore || (hasSpaceAfter && length == 2))
        case .strong, .accent: return length > 1 || hasSpaceBefore || hasSpaceAfter
        }
    }

    /// Whether it is a line by itself, with no label.
    var joins: Bool {
        if hasHead { return true }
        if isWeak { return family == .plain && hasSpaceBefore && hasSpaceAfter }
        return family != .dashed || hasSpaceBefore
    }

    /// `-R4->` opens a label; `->` does not, and neither does `<- B`.
    var opensLabel: Bool { !endArrow && (startArrow ? !hasSpaceAfter : !isWeak || hasSpaceBefore) }
}

/// What is wrong with a line, in words for whoever wrote it.
struct KnowledgeProblem: Error {
    let message: String

    init(_ message: String) { self.message = message }
}
