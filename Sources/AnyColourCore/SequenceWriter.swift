import Foundation

public extension SequenceDiagram {
    /// The diagram as text that Mermaid reads, and `init(_:)` too.
    var text: String { lines.joined(separator: "\n") + "\n" }

    private var lines: [String] {
        var written = ["sequenceDiagram"]
        func add(_ line: String, _ depth: Int = 0) {
            written.append(String(repeating: "    ", count: depth + 1) + line)
        }
        let heading = SequenceWords.escaped(title)
        if !heading.isEmpty { add("title: \(heading)") }
        if let numbering {
            let isUsual = numbering == Numbering()
            add(isUsual ? "autonumber" : "autonumber \(numbering.start) \(numbering.step)")
        }
        for participant in participants {
            let name = SequenceWords.escaped(participant.title)
            let kind = participant.isActor ? "actor" : "participant"
            add("\(kind) \(participant.id)" + (name == participant.id ? "" : " as \(name)"))
        }
        var open: [Block] = []
        for step in steps {
            switch step.kind {
            case .open(let block, let words):
                add(Self.line(block.rawValue, words), open.count)
                open.append(block)
            case .branch(let words):
                let word = open.last?.branch ?? "else"
                add(Self.line(word, words), open.count - 1)
            case .close:
                _ = open.popLast()
                add("end", open.count)
            default: add(Self.line(for: step.kind), open.count)
            }
        }
        return written
    }

    /// A word of the language and what follows it, if anything does.
    private static func line(_ word: String, _ words: String) -> String {
        words.isEmpty ? word : "\(word) \(SequenceWords.escaped(words))"
    }

    private static func line(for kind: Step.Kind) -> String {
        switch kind {
        case .message(let message):
            return "\(message.from)\(SequenceArrow.sign(for: message))\(sign(for: message.bar))\(message.to): "
                + SequenceWords.escaped(message.words)
        case .note(let note):
            let side =
                switch note.side {
                case .over: "over"
                case .left: "left of"
                case .right: "right of"
                }
            return "Note \(side) \(note.of.joined(separator: ",")): \(SequenceWords.escaped(note.words))"
        case .activate(let id): return "activate \(id)"
        case .deactivate(let id): return "deactivate \(id)"
        case .aside(let line): return line
        case .open, .branch, .close: return ""
        }
    }

    private static func sign(for bar: Message.Bar) -> String {
        switch bar {
        case .unchanged: ""
        case .begins: "+"
        case .ends: "-"
        }
    }

    // MARK: Names

    /// Words that mean something at the beginning of a line.
    private static let reserved: Set = [
        "end", "note", "loop", "alt", "opt", "par", "critical", "break", "rect", "else", "and", "option", "box",
        "participant", "actor", "activate", "deactivate", "create", "destroy", "autonumber", "title", "link", "links",
        "properties", "details", "over", "left", "right", "as", "x",
    ]

    internal static func isReserved(_ word: some StringProtocol) -> Bool { reserved.contains(word.lowercased()) }

    /// What the text can call a new participant: its name without spaces and signs, unless that is taken.
    func freeID(for name: String) -> String {
        var stem = String(name.filter { ($0.isLetter || $0.isNumber) && $0.isASCII }.prefix(24))
        if stem.isEmpty || Self.isReserved(stem) { stem = "P\(stem)" }
        let taken = Set(participants.map(\.id))
        guard taken.contains(stem) else { return stem }
        var number = 2
        while taken.contains("\(stem)\(number)") { number += 1 }
        return "\(stem)\(number)"
    }
}
