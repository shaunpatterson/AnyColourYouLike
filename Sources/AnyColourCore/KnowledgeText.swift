import Foundation

/// A knowledge map as text: a fact on each line, such as `Record -> Chunk` or `Ann -knows-> Ben`.
///
/// Also a line for each kind of node, such as `Main: Record`, and lists of three from a table: `Ann, knows, Ben`.
/// Names with the same words after a `#` are nodes of their own that show only the words: `Chunk#1`, `Chunk#2`.
public struct KnowledgeText: Equatable, Sendable {
    public struct Name: Equatable, Sendable {
        public var words: String
        /// Tells it from others with the same words, and is not shown.
        public var tag: String?

        init(_ words: String, _ tag: String?) { (self.words, self.tag) = (words, tag) }
        init(_ words: String) { self.init(words, nil) }

        /// The same for names that people would say are the same.
        var key: String { tag.map { "\(sameWords)\n\($0.lowercased())" } ?? sameWords }
        var sameWords: String { words.lowercased() }
    }

    public struct Node: Equatable, Sendable {
        public var name: Name
        /// `nil` when nothing is said about it.
        public var kind: NodeKind?
    }

    public struct Fact: Equatable, Sendable {
        /// Places in `nodes`.
        public var from: Int
        public var to: Int
        public var label = ""
        public var kind = LineKind.solid
        /// Whether there is an arrow where it ends, and where it starts.
        public var arrow = true
        public var backArrow = false
    }

    /// What cannot be understood, for the person to put right.
    public struct Problem: Equatable, Sendable {
        /// Counted from 1.
        public let line: Int
        public let message: String
    }

    /// More than this is a database, and takes too long to lay out while typing.
    public static let nodeLimit = 400
    static let factLimit = 1_200

    public internal(set) var nodes: [Node] = []
    public internal(set) var facts: [Fact] = []
    public internal(set) var problems: [Problem] = []

    public init(_ text: String) {
        var reader = KnowledgeReader()
        reader.read(text)
        (nodes, facts, problems) = (reader.nodes, reader.facts, reader.problems)
    }

    init(nodes: [Node], facts: [Fact]) { (self.nodes, self.facts) = (nodes, facts) }

    public var isEmpty: Bool { nodes.isEmpty }
}

/// Reads line after line, and leaves out those it cannot make sense of.
private struct KnowledgeReader {
    typealias Name = KnowledgeText.Name

    /// `Something: name, name` where the first word is no kind. Only once all names are known is it clear whether
    /// one was meant.
    private struct Doubtful {
        let line: Int
        let word: String
        let names: [Name]
    }

    private static let kinds: [String: NodeKind] = [
        "main": .main, "item": .item, "items": .item, "detail": .detail, "details": .detail, "faded": .faded,
    ]
    /// What the first line of a table may say.
    private static let headings: [Set<String>] = [
        ["subject", "source", "from", "start", "node 1"], ["relation", "relationship", "predicate", "label", "edge"],
        ["object", "target", "to", "end", "node 2"],
    ]
    private static let parts = "Write three parts, such as Ann, knows, Ben, or an arrow between two names."

    private(set) var nodes: [KnowledgeText.Node] = []
    private(set) var facts: [KnowledgeText.Fact] = []
    private(set) var problems: [KnowledgeText.Problem] = []
    private var places: [String: Int] = [:]
    /// Said of all nodes with the same words, unless one has a kind of its own.
    private var shared: [String: NodeKind] = [:]
    private var kindOnly: [Name] = []
    private var doubtful: [Doubtful] = []

    mutating func read(_ text: String) {
        for (i, line) in text.split(omittingEmptySubsequences: false, whereSeparator: \.isNewline).enumerated() {
            guard !line.allSatisfy(\.isWhitespace) else { continue }
            guard nodes.count < KnowledgeText.nodeLimit, facts.count < KnowledgeText.factLimit else {
                note("That is more than one map can hold. Leave out what is after line \(i).", at: i + 1)
                break
            }
            do throws(KnowledgeProblem) { try read(line, at: i + 1) } catch { note(error.message, at: i + 1) }
        }
        settleKinds()
        problems.sort { $0.line < $1.line }
    }

    private mutating func note(_ message: String, at line: Int) {
        problems.append(KnowledgeText.Problem(line: line, message: message))
    }

    private mutating func settleKinds() {
        // A name that is only given a kind is a node too.
        for name in kindOnly where name.tag != nil || !nodes.contains(where: { $0.name.sameWords == name.sameWords }) {
            _ = place(of: name)
        }
        for doubt in doubtful {
            if doubt.names.contains(where: { name in nodes.contains { $0.name.sameWords == name.sameWords } }) {
                note(
                    "“\(doubt.word)” is not a kind. The kinds are main, item, detail and faded.", at: doubt.line)
            } else {
                _ = place(of: Name("\(doubt.word): \(doubt.names.map(\.words).joined(separator: ", "))"))
            }
        }
        for i in nodes.indices where nodes[i].kind == nil { nodes[i].kind = shared[nodes[i].name.sameWords] }
    }

    // MARK: One line

    private mutating func read(_ line: Substring, at number: Int) throws(KnowledgeProblem) {
        if let (word, rest) = Self.kind(before: Self.withoutBullet(line)), let kind = Self.kinds[word.lowercased()] {
            let links = try LineScanner.links(in: LineScanner.pieces(of: rest))
            try give(kind, to: names(in: links.ends[0]), word)
            if !links.marks.isEmpty { try add(links) }
            return
        }
        if let row = try TableRow(line) {
            try add(row, isFirst: nodes.isEmpty)
            return
        }
        let pieces = try LineScanner.pieces(of: Self.withoutBullet(line))
        if !pieces.contains(where: \.isMark), let (word, rest) = Self.prefix(of: pieces) {
            doubtful.append(Doubtful(line: number, word: word, names: names(in: rest)))
            return
        }
        try add(LineScanner.links(in: pieces))
    }

    /// The kind that a line begins with, as it is written, and what comes after it.
    private static func kind(before line: Substring) -> (word: String, rest: Substring)? {
        guard let colon = line.firstIndex(of: ":") else { return nil }
        let word = line[..<colon].trimmingCharacters(in: .whitespaces)
        return kinds[word.lowercased()] == nil ? nil : (word, line[line.index(after: colon)...])
    }

    /// Lists copied from notes have a dot or a dash in front.
    private static func withoutBullet(_ line: Substring) -> Substring {
        let start = line.drop(while: \.isWhitespace)
        guard let first = start.first, "-*•–".contains(first), start.dropFirst().first?.isWhitespace == true else {
            return start
        }
        return start.dropFirst().drop(while: \.isWhitespace)
    }

    /// One word before a colon that may be meant for a kind.
    private static func prefix(of pieces: [LineScanner.Piece]) -> (word: String, rest: [LineScanner.Piece])? {
        guard case .words(let first) = pieces.first, let colon = first.firstIndex(of: ":") else { return nil }
        let word = first[..<colon].trimmingCharacters(in: .whitespaces)
        let rest = String(first[first.index(after: colon)...])
        // Not an address or a time of day.
        guard !word.isEmpty, !word.contains(" "), rest.first?.isWhitespace == true else { return nil }
        return (word, [.words(rest)] + pieces.dropFirst())
    }

    private mutating func give(_ kind: NodeKind, to names: [Name], _ word: String) throws(KnowledgeProblem) {
        guard !names.isEmpty else {
            throw KnowledgeProblem("Say which names are \(word.lowercased()), such as \(word): Record.")
        }
        for name in names {
            if name.tag == nil { shared[name.sameWords] = kind } else { nodes[place(of: name)].kind = kind }
            kindOnly.append(name)
        }
    }

    private func names(in pieces: [LineScanner.Piece]) -> [Name] {
        pieces.split { $0 == .comma }.compactMap { Name(Array($0)) }
    }

    private mutating func add(_ line: LineScanner.Links) throws(KnowledgeProblem) {
        let groups = line.ends.map(names)
        guard groups.count > 1 else {
            guard let only = groups.first, !only.isEmpty else { return }
            guard only.count == 1 else {
                throw KnowledgeProblem(Self.parts + " Put quotes around a name with a comma.")
            }
            _ = place(of: only[0])
            return
        }
        if groups[0].isEmpty { throw KnowledgeProblem("There is no name before the arrow.") }
        if groups.dropFirst().contains(where: \.isEmpty) { throw KnowledgeProblem("There is no name after the arrow.") }
        for (i, mark) in line.marks.enumerated() {
            for a in groups[i] {
                for b in groups[i + 1] {
                    let isTurned = mark.startArrow && !mark.endArrow
                    let (from, to) = isTurned ? (place(of: b), place(of: a)) : (place(of: a), place(of: b))
                    guard from != to else {
                        throw KnowledgeProblem(
                            "“\(a.words)” cannot lead to itself. For two alike, write \(a.words)#1 and \(a.words)#2.")
                    }
                    facts.append(
                        KnowledgeText.Fact(
                            from: from, to: to, label: mark.label, kind: mark.kind,
                            arrow: mark.startArrow || mark.endArrow, backArrow: mark.startArrow && mark.endArrow))
                }
            }
        }
    }

    private mutating func add(_ row: TableRow, isFirst: Bool) throws(KnowledgeProblem) {
        let cells = row.cells
        if isFirst, zip(cells, Self.headings).allSatisfy({ $1.contains($0.words.lowercased()) }) { return }
        guard cells.count == 3 else { throw KnowledgeProblem(Self.parts) }
        if cells[0].words.isEmpty { throw KnowledgeProblem("The first of the three parts is empty.") }
        if cells[2].words.isEmpty { throw KnowledgeProblem("The last of the three parts is empty.") }
        let (from, to) = (place(of: cells[0]), place(of: cells[2]))
        guard from != to else { throw KnowledgeProblem("“\(cells[0].words)” cannot lead to itself.") }
        let label = cells[1].words.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        facts.append(KnowledgeText.Fact(from: from, to: to, label: label))
    }

    private mutating func place(of name: Name) -> Int {
        if let known = places[name.key] { return known }
        places[name.key] = nodes.count
        nodes.append(KnowledgeText.Node(name: name))
        return nodes.count - 1
    }
}
