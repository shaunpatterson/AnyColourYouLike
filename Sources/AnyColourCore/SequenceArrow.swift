import Foundation

/// How messages are written between the names of two participants.
struct SequenceArrow {
    typealias Message = SequenceDiagram.Message

    let sign: String
    let isDashed: Bool
    let tip: Message.Tip
    let isTwoWay: Bool

    private init(_ sign: String, dashed: Bool, _ tip: Message.Tip, twoWay: Bool = false) {
        (self.sign, isDashed, self.tip, isTwoWay) = (sign, dashed, tip, twoWay)
    }

    /// Longest first, because `->` also begins `->>`. Those with a `>` cannot be part of a name, and the others can.
    private static let plain: [Self] = [
        Self("<<-->>", dashed: true, .filled, twoWay: true), Self("<<->>", dashed: false, .filled, twoWay: true),
        Self("-->>", dashed: true, .filled), Self("->>", dashed: false, .filled), Self("-->", dashed: true, .bare),
        Self("->", dashed: false, .bare),
    ]
    private static let lettered: [Self] = [
        Self("--x", dashed: true, .cross), Self("-x", dashed: false, .cross), Self("--)", dashed: true, .open),
        Self("-)", dashed: false, .open),
    ]

    /// An arrow with what is on both sides of it.
    struct Found {
        let from: Substring
        let arrow: SequenceArrow
        let to: Substring
    }

    /// The first one in a text.
    static func find(in text: Substring) -> Found? {
        for kinds in [plain, lettered] {
            for i in text.indices where text[i] == "-" || text[i] == "<" {
                if let arrow = kinds.first(where: { text[i...].hasPrefix($0.sign) }) {
                    return Found(
                        from: text[..<i].trimmed, arrow: arrow,
                        to: text[i...].dropFirst(arrow.sign.count).trimmed)
                }
            }
        }
        return nil
    }

    static func begins(_ text: Substring) -> Bool { (plain + lettered).contains { text.hasPrefix($0.sign) } }

    static func sign(for message: Message) -> String {
        (plain + lettered).first {
            $0.isDashed == message.isDashed && $0.isTwoWay == message.isTwoWay
                && ($0.isTwoWay || $0.tip == message.tip)
        }?.sign ?? "->>"
    }
}

/// Words as Mermaid writes them in one line, where some signs would end the line or be taken for something else.
enum SequenceWords {
    private static let longest = 2_000
    private static let names = ["quot": "\"", "lt": "<", "gt": ">", "amp": "&", "nbsp": " "]

    static func escaped(_ words: String) -> String {
        let lines = words.trimmed.split(omittingEmptySubsequences: false, whereSeparator: \.isNewline).map { line in
            var result = ""
            for sign in line.trimmed {
                switch sign {
                case "#": result += "#35;"
                case ";": result += "#59;"
                default: result.append(sign)
                }
            }
            return result.replacing(/<(?=br)/.ignoresCase(), with: "#lt;")
        }
        let text = lines.joined(separator: "<br/>")
        // `wrap:` would be an order, and a line of words cannot begin as an arrow does.
        if text.firstMatch(of: order) != nil { return text.replacing(":", with: "#58;", maxReplacements: 1) }
        if SequenceArrow.begins(text[...]) {
            return (text.hasPrefix("<") ? "#lt;" : "#45;") + text.dropFirst()
        }
        return text
    }

    /// The words as they are read. A text of any length may come in.
    static func plain(_ text: Substring) -> String {
        let start = text.trimmed
        let words = (start.firstMatch(of: order).map { start[$0.range.upperBound...] } ?? start).prefix(longest)
        let lines = words.replacing(/<br\s*\/?>/.ignoresCase(), with: "\n")
        let read = lines.replacing(/#(\w{1,8});/) { found in
            if let name = names[String(found.output.1)] { return name }
            guard let number = UInt32(found.output.1), let sign = Unicode.Scalar(number), number >= 32 else {
                return String(found.output.0)
            }
            return String(Character(sign))
        }
        let each = read.split(omittingEmptySubsequences: false, whereSeparator: \.isNewline).map { String($0.trimmed) }
        return String(each.joined(separator: "\n").trimmed)
    }

    nonisolated(unsafe) private static let order = /^(no)?wrap:/.ignoresCase()
}

public extension SequenceDiagram {
    /// Words as they are kept: without space around them and in each line. Whatever was typed is brought to this.
    static func tidied(_ words: String) -> String { SequenceWords.plain(SequenceWords.escaped(words)[...]) }

    /// The diagram as it is read back from its text.
    internal var tidied: Self {
        var next = self
        next.title = Self.tidied(title)
        for i in next.participants.indices {
            next.participants[i].name = Self.tidied(next.participants[i].title)
        }
        for i in next.steps.indices { next.steps[i].kind = next.steps[i].kind.tidied }
        return next
    }

    /// What the text can call somebody: the name, but for signs that would end it there or be taken for an arrow.
    internal static func identifier(_ name: some StringProtocol) -> String {
        let kept = String(name.trimmed.prefix(200).filter { !":,;<>#{}@+%`\"".contains($0) && !$0.isNewline })
        var id = String(kept.trimmed.drop { $0 == "-" }.trimmed)
        if id.contains("-x") || id.contains("-)") { id = id.replacing("-", with: "_") }
        // "loop two" would begin a loop, and "one as two" be one with the name of two.
        let isTaken = id.split(separator: " ").first.map { isReserved($0) } ?? false
        if isTaken || "\(id) ".contains(" as ") { id = id.replacing(" ", with: "_") }
        return id
    }
}

private extension SequenceDiagram.Step.Kind {
    var tidied: Self {
        switch self {
        case .message(var message):
            message.words = SequenceDiagram.tidied(message.words)
            if message.isTwoWay { message.tip = .filled }
            return .message(message)
        case .note(var note):
            note.words = SequenceDiagram.tidied(note.words)
            return .note(note)
        case .open(let block, let words): return .open(block, words: SequenceDiagram.tidied(words))
        case .branch(let words): return .branch(words: SequenceDiagram.tidied(words))
        case .activate, .deactivate, .close, .aside: return self
        }
    }
}
