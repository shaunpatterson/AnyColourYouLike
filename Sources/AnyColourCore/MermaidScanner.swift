import Foundation

/// Goes through one statement of a flowchart from left to right.
struct MermaidScanner {
    typealias Shape = MermaidFlowchart.Node.Shape

    struct Label {
        var text: String
        var shape: Shape
    }

    private struct Brackets {
        var open: String
        var close: String
        var shape: Shape

        init(_ open: String, _ close: String, _ shape: Shape) {
            (self.open, self.close, self.shape) = (open, close, shape)
        }
    }

    /// Longest first, because `[` also begins `[[`.
    private static let brackets: [Brackets] = [
        .init("(((", ")))", .circle), .init("([", "])", .stadium), .init("[[", "]]", .subroutine),
        .init("[(", ")]", .cylinder), .init("((", "))", .circle), .init("{{", "}}", .hexagon),
        .init("[/", "/]", .leaning), .init("[/", "\\]", .trapezoid), .init("[\\", "\\]", .leaning),
        .init("[\\", "/]", .trapezoid), .init("[", "]", .box), .init("(", ")", .rounded),
        .init("{", "}", .diamond), .init(">", "]", .flag),
    ]
    private static let textLimit = 2_000
    /// What a link is drawn with. It may be of any length.
    private static let strokes: Set<Character> = ["-", "=", ".", "~"]

    /// What a kind of node is written in.
    static func brackets(for shape: Shape) -> (open: String, close: String) {
        // The circle of one ring comes after the one of two.
        let kind = brackets.last { $0.shape == shape && !$0.open.hasSuffix("\\") } ?? brackets[0]
        return (kind.open, kind.close)
    }

    private var rest: Substring

    init(_ text: Substring) { rest = text.trimmed }

    var isAtEnd: Bool { rest.isEmpty }

    mutating func skip(_ sign: String) -> Bool {
        guard rest.hasPrefix(sign) else { return false }
        rest = rest.dropFirst(sign.count).trimmed
        return true
    }

    /// The name of a node: letters, digits and a few signs, but a dash only inside, as links are made of them.
    mutating func identifier() -> String? {
        var end = rest.startIndex
        while end < rest.endIndex {
            let sign = rest[end]
            let next = rest.index(after: end)
            let isInside = end > rest.startIndex && next < rest.endIndex && Self.isLetter(rest[next])
            guard Self.isLetter(sign) || ((sign == "-" || sign == ".") && isInside) else { break }
            end = next
        }
        guard end > rest.startIndex else { return nil }
        defer { rest = rest[end...] }
        return String(rest[..<end].prefix(Self.textLimit))
    }

    private static func isLetter(_ sign: Character) -> Bool {
        sign.isLetter || sign.isNumber || sign == "_" || sign == "$" || sign == "#" || sign == "*" || sign == "+"
    }

    /// `:::name`
    mutating func className() -> String? {
        guard rest.hasPrefix(":::") else {
            rest = rest.trimmed
            return nil
        }
        rest = rest.dropFirst(3)
        defer { rest = rest.trimmed }
        return identifier()
    }

    /// The words of a node in the brackets that say what shape it has.
    mutating func label() -> Label? {
        var start = rest
        // `subgraph one [Title]` has a space, which a node may not have.
        while start.first == " " { start.removeFirst() }
        // `[/"a ]"/]` has its words in quotes, so what ends first in them does not count.
        let isSlanted = start.dropFirst(2).trimmed.first == "\""
        var (best, after): (Label?, Substring.Index) = (nil, start.endIndex)
        for kind in Self.brackets where start.hasPrefix(kind.open) {
            let inside = start.dropFirst(kind.open.count)
            // `[/a\]` begins as `[/a/]` does: the one that ends first is meant.
            guard let end = Self.end(of: inside, at: kind.close),
                best == nil || end.upperBound < after && !(isSlanted && kind.open == "[")
            else {
                continue
            }
            best = Label(text: Self.plain(inside[..<end.lowerBound]), shape: kind.shape)
            after = end.upperBound
            if kind.open != "[/", kind.open != "[\\" { break }
        }
        if best != nil { rest = rest[after...] }
        return best
    }

    /// Where `close` is, but not in quotes.
    private static func end(of text: Substring, at close: String) -> Range<Substring.Index>? {
        var from = text.startIndex
        let trimmed = text.trimmed
        if trimmed.first == "\"" {
            guard let quote = trimmed.dropFirst().firstIndex(of: "\"") else { return nil }
            from = text.index(after: quote)
        }
        return text[from...].range(of: close)
    }

    // MARK: Links

    /// `-->`, `-. words .->`, `==>|words|` and the like, with everything but its ends.
    mutating func link() -> MermaidFlowchart.Edge? {
        rest = rest.trimmed
        var edge = MermaidFlowchart.Edge(from: "", to: "")
        var ahead = rest
        if let first = ahead.first, "<xo".contains(first), ahead.dropFirst().first.map(Self.strokes.contains) == true {
            edge.startArrow = true
            ahead.removeFirst()
        }
        let stroke = ahead.prefix(while: Self.strokes.contains)
        guard stroke.count >= 2 else { return nil }
        note(stroke, on: &edge)
        ahead = ahead.dropFirst(stroke.count)
        if Self.takeHead(&ahead) {
            edge.endArrow = true
        } else {
            edge.endArrow = false
            // `-- words -->` has its words in the middle, and `---` has none.
            if stroke.count == 2, stroke != "~~", let words = Self.middle(of: &ahead) {
                edge.text = words
                edge.endArrow = Self.takeHead(&ahead)
            }
        }
        rest = ahead.trimmed
        if skip("|"), let bar = Self.end(of: rest, at: "|") {
            edge.text = Self.plain(rest[..<bar.lowerBound])
            rest = rest[bar.upperBound...].trimmed
        }
        return edge
    }

    private func note(_ stroke: Substring, on edge: inout MermaidFlowchart.Edge) {
        (edge.isDotted, edge.isThick) = (stroke.contains("."), stroke.contains("="))
        edge.isHidden = stroke.contains("~")
    }

    /// `>`, or the cross or circle some links end in, when what follows is not the name of a node.
    private static func takeHead(_ text: inout Substring) -> Bool {
        guard let sign = text.first else { return false }
        let next = text.dropFirst().first
        guard sign == ">" || ("xo".contains(sign) && (next == nil || next == " " || next == "|")) else { return false }
        text.removeFirst()
        return true
    }

    /// The words before the second half of a link, which is taken too, but for its head.
    private static func middle(of text: inout Substring) -> String? {
        var i = text.startIndex
        while i < text.endIndex {
            let stroke = text[i...].prefix(while: strokes.contains)
            if stroke.count >= 2 {
                defer { text = text[stroke.endIndex...] }
                return plain(text[..<i])
            }
            i = stroke.isEmpty ? text.index(after: i) : stroke.endIndex
        }
        return nil
    }

    // MARK: Words

    /// Words as they are read, without quotes, marks of Markdown and codes.
    static func plain(_ text: Substring) -> String {
        var words = text.trimmed
        // By scalars, as an accent at the start of the words joins the quote before it.
        for mark in ["\"", "`"] as [Unicode.Scalar] {
            let all = words.unicodeScalars
            if all.count > 1, all.first == mark, all.last == mark { words = Substring(all.dropFirst().dropLast()) }
        }
        // Codes for signs, and marks of Markdown. Read once from left to right, as what a code stands for may look like
        // another.
        let codes = /<br ?\/?>|\\n|\*\*|(?:&#|#|&)(?:quot|lt|gt|amp|[0-9]{1,7});/.matchingSemantics(.unicodeScalar)
        return String(words.replacing(codes) { sign(for: $0.output) }.prefix(textLimit))
    }

    private static func sign(for code: Substring) -> String {
        if code.first == "*" { return "" }
        guard code.last == ";" else { return "\n" }
        let name = code.drop { "&#".contains($0) }.dropLast()
        switch name {
        case "quot": return "\""
        case "lt": return "<"
        case "gt": return ">"
        case "amp": return "&"
        default: return UInt32(name).flatMap(Unicode.Scalar.init).map { String(Character($0)) } ?? String(code)
        }
    }

    /// Words as they are written, so that `plain` gives them back.
    static func quoted(_ words: String) -> String {
        var safe = ""
        for sign in words {
            if sign.isNewline {
                safe += "<br/>"
            } else {
                for scalar in sign.unicodeScalars { safe += code(for: scalar) }
            }
        }
        return "\"\(safe)\""
    }

    private static func code(for sign: Unicode.Scalar) -> String {
        switch sign {
        case "\"": "#quot;"
        case "<": "#lt;"
        case ">": "#gt;"
        case "#", "&", "|", "`", "*", "\\": "#\(sign.value);"
        default: String(sign)
        }
    }
}
