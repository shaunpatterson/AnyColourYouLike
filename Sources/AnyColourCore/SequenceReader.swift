import Foundation

/// What is odd about a line of the text of a sequence diagram, in words for somebody who may not know the language.
public struct SequenceProblem: Equatable, Sendable {
    /// Counted from 1.
    public let line: Int
    public let message: String
    /// Whether it has to be put right. Otherwise something was left out, and the rest is fine.
    public let isError: Bool

    public var text: String { "Line \(line): \(message)" }
}

public extension SequenceDiagram {
    /// The diagram, or `nil` when `text` is not one. It may be in a fence of three backticks, as chatbots write it.
    init?(_ text: String) {
        guard Self.isWritten(in: text) else { return nil }
        self = Self.reading(text).diagram
        if isEmpty { return nil }
    }

    /// Whether a text says that it is a sequence diagram.
    static func isWritten(in text: String) -> Bool {
        text.utf8.count <= lengthLimit && SequenceReader.start(of: SequenceReader.lines(of: text)) != nil
    }

    /// All that can be read of a text, and what is odd about the rest. Its first line may be missing.
    static func reading(_ text: String) -> (diagram: Self, problems: [SequenceProblem]) {
        guard text.utf8.count <= lengthLimit else {
            let problem = SequenceProblem(line: 1, message: "This text is too long for one diagram.", isError: true)
            return (Self(), [problem])
        }
        var reader = SequenceReader()
        reader.read(text)
        return (reader.diagram, reader.problems.sorted { $0.line < $1.line })
    }
}

/// Reads line by line. What it does not know it says, and goes on.
struct SequenceReader {
    typealias Diagram = SequenceDiagram

    var diagram = Diagram()
    private(set) var problems: [SequenceProblem] = []
    var known: Set<String> = []
    /// The blocks that are open, with the line each began in. `nil` is one that is left out.
    private var open: [(block: Diagram.Block?, line: Int)] = []
    private var isTooLong = false
    var busy: [String: Int] = [:]
    private var line = 0

    // MARK: Lines

    struct Line {
        let number: Int
        let text: Substring
    }

    static func lines(of text: String) -> [Line] {
        text.split(omittingEmptySubsequences: false, whereSeparator: \.isNewline).enumerated()
            .map { Line(number: $0 + 1, text: $1.trimmed) }
            .filter { !$0.text.isEmpty }
    }

    /// The place after the line that says what it is.
    static func start(of lines: [Line]) -> Int? {
        var i = 0
        if lines.first?.text.hasPrefix("```") == true { i += 1 }
        if lines.dropFirst(i).first?.text == "---",
            let end = lines.dropFirst(i + 1).firstIndex(where: { $0.text == "---" })
        {
            i = end + 1
        }
        while i < lines.count, lines[i].text.hasPrefix("%%") { i += 1 }
        guard i < lines.count, lines[i].text.prefix(while: { $0 != ";" }).trimmed == "sequenceDiagram" else {
            return nil
        }
        return i + 1
    }

    mutating func read(_ text: String) {
        let lines = Self.lines(of: text)
        let start = Self.start(of: lines)
        let first = start ?? (lines.first?.text.hasPrefix("```") == true ? 1 : 0)
        // What comes before the first line of the diagram may name it.
        for before in lines[..<first] {
            if before.text.hasPrefix("title:") {
                diagram.title = SequenceWords.plain(before.text.dropFirst(6))
            } else if before.text.hasPrefix("%%") {
                add(.aside(String(before.text)))
            }
        }
        if let start {
            // More may follow on the line that says what it is.
            let head = lines[start - 1]
            line = head.number
            for statement in Self.statements(in: head.text).dropFirst() { read(statement: statement) }
        }
        for next in lines[first...] {
            if next.text.hasPrefix("```") { break }
            line = next.number
            for statement in Self.statements(in: next.text) { read(statement: statement) }
        }
        close()
    }

    /// Parts between semicolons, but for those that end the code of a sign, as in `#35;`.
    private static func statements(in line: Substring) -> [Substring] {
        if line.hasPrefix("%%") { return [line] }
        var found: [Substring] = []
        var start = line.startIndex
        for i in line.indices where line[i] == ";" {
            let code = line[start..<i].reversed().prefix { $0.isLetter || $0.isNumber }
            let sign = line[start..<i].dropLast(code.count).last
            if !code.isEmpty, sign == "#" { continue }
            found.append(line[start..<i].trimmed)
            start = line.index(after: i)
        }
        return (found + [line[start...].trimmed]).filter { !$0.isEmpty }
    }

    private mutating func close() {
        while let (block, begun) = open.popLast() {
            if block == nil { continue }
            line = begun
            say("This “\(block?.rawValue ?? "")” is not closed. Put a line that says “end” after its last step.")
            add(.close)
        }
    }

    // MARK: Statements

    /// Something that has to be put right.
    mutating func say(_ message: String) {
        problems.append(SequenceProblem(line: line, message: message, isError: true))
    }

    /// Something that does no harm.
    mutating func mention(leftOut message: String) {
        problems.append(SequenceProblem(line: line, message: message, isError: false))
    }

    /// Adds a step if there is room for it. There always is for the end of a block, which is kept free from when the
    /// block opens: without it the diagram would make no sense.
    @discardableResult
    mutating func add(_ kind: Diagram.Step.Kind) -> Bool {
        let needed =
            switch kind {
            case .open: 2
            case .close: 0
            default: 1
            }
        let ends = open.count { $0.block != nil }
        guard needed == 0 || diagram.steps.count + ends + needed <= Diagram.stepLimit else {
            if !isTooLong { say(Self.tooLong) }
            isTooLong = true
            return false
        }
        diagram.steps.append(.init(kind))
        return true
    }

    private static let tooLong = "This diagram has too many steps."

    private mutating func read(statement: Substring) {
        if statement.hasPrefix("%%") {
            add(.aside(String(statement)))
            return
        }
        let (word, rest) = statement.firstWord
        // Somebody may be called Loop.
        if SequenceArrow.begins(rest), rest.contains(":") {
            readMessage(statement)
            return
        }
        let key = word.lowercased()
        if let block = Diagram.Block(rawValue: key) {
            let isAdded = add(.open(block, words: SequenceWords.plain(rest)))
            open.append((isAdded ? block : nil, line))
        } else if !readParts(key, rest), !readPeople(key, rest), !readRest(key, rest, statement) {
            readMessage(statement)
        }
    }

    /// What divides and ends blocks.
    private mutating func readParts(_ key: String, _ rest: Substring) -> Bool {
        switch key {
        case "else", "and", "option":
            if let around = open.last?.block, around.branch == key {
                add(.branch(words: SequenceWords.plain(rest)))
            } else {
                let opener = Diagram.Block.allCases.first { $0.branch == key }?.rawValue ?? ""
                say("“\(key)” only goes inside “\(opener)”.")
            }
        case "end" where rest.isEmpty:
            guard let last = open.popLast() else {
                say("There is nothing here for this “end” to close.")
                return true
            }
            if last.block != nil { add(.close) }
        case "box":
            open.append((nil, line))
            mention(leftOut: "The box around these participants is left out.")
        default: return false
        }
        return true
    }

    private mutating func readPeople(_ key: String, _ rest: Substring) -> Bool {
        switch key {
        case "participant", "actor": declare(rest, isActor: key == "actor")
        case "create":
            let (kind, name) = rest.firstWord
            declare(name.isEmpty ? kind : name, isActor: kind.lowercased() == "actor")
            mention(leftOut: "Everyone is shown from the start, also who is created on the way.")
        case "destroy": mention(leftOut: "Nobody’s line ends early, so this is left out.")
        case "activate", "deactivate":
            guard let id = mention(rest) else {
                say("Say who, as in “\(key) Server”.")
                return true
            }
            if key == "activate" { begin(id) } else { end(id) }
            add(key == "activate" ? .activate(id) : .deactivate(id))
        case "note": readNote(rest)
        default: return false
        }
        return true
    }

    private mutating func readRest(_ key: String, _ rest: Substring, _ whole: Substring) -> Bool {
        switch key {
        case "autonumber": readNumbering(rest)
        case "title", "title:": diagram.title = SequenceWords.plain(rest)
        case "acctitle", "acctitle:", "accdescr", "accdescr:", "link", "links", "properties", "details":
            add(.aside(String(whole)))
        default: return false
        }
        return true
    }

    private mutating func readNumbering(_ rest: Substring) {
        let words = rest.split(separator: " ")
        if words.first == "off" {
            mention(leftOut: "Either all messages are numbered or none, so this is left out.")
            return
        }
        let numbers = words.map { Int($0) ?? -1 }
        guard numbers.count <= 2, numbers.allSatisfy({ (0...1_000_000).contains($0) }) else {
            say("After “autonumber” comes nothing, or the first number and the step, as in “autonumber 10 5”.")
            return
        }
        diagram.numbering = .init(start: numbers.first ?? 1, step: numbers.dropFirst().first ?? 1)
    }
}
