import Foundation

/// Reads a flowchart statement by statement. What it does not know, such as `click`, it passes over: half a chart is
/// worth more than a message that something in line 12 is odd.
struct MermaidReader {
    var chart = MermaidFlowchart()
    /// Where each node is in `chart.nodes`.
    private var places: [String: Int] = [:]
    private var groupIDs: [String: Int] = [:]
    private var open: [Int] = []
    private var classes: [String: Style] = [:]
    /// The classes each node has been given, which may be described later on.
    private var worn: [String: [String]] = [:]

    struct Style {
        var fill, stroke, color: RGBA?
    }

    mutating func read(_ text: String) -> Bool {
        var lines = Self.lines(of: text)[...]
        guard let header = lines.popFirst(), readHeader(header) else { return false }
        for line in lines {
            for statement in Self.statements(in: line) { read(statement: statement) }
        }
        for (id, names) in worn { for name in names { classes[name].map { wear($0, on: id) } } }
        return true
    }

    // MARK: Lines

    /// Without the fence, front matter, comments and empty lines.
    private static func lines(of text: String) -> [Substring] {
        var lines = text.split(whereSeparator: \.isNewline).map(\.trimmed).filter { !$0.isEmpty }[...]
        if let first = lines.first, first.hasPrefix("```") {
            lines = lines.dropFirst().prefix { !$0.hasPrefix("```") }
        }
        if lines.first == "---", let end = lines.dropFirst().firstIndex(of: "---") { lines = lines[(end + 1)...] }
        return lines.filter { !$0.hasPrefix("%%") }
    }

    private mutating func readHeader(_ line: Substring) -> Bool {
        let words = line.split { $0 == " " || $0 == ";" }
        guard let first = words.first, ["graph", "flowchart", "flowchart-elk"].contains(first), words.count <= 2 else {
            return false
        }
        chart.direction = Self.direction(words.dropFirst().first)
        return true
    }

    private static func direction(_ word: Substring?) -> MermaidFlowchart.Direction {
        word.flatMap { MermaidFlowchart.Direction(rawValue: $0.uppercased()) } ?? .down
    }

    /// Parts between semicolons, but for those in quotes and brackets.
    private static func statements(in line: Substring) -> [Substring] {
        var found: [Substring] = []
        var (depth, isQuoted) = (0, false)
        var start = line.startIndex
        for i in line.indices {
            switch line[i] {
            case "\"": isQuoted.toggle()
            case "[", "(", "{": depth += 1
            case "]", ")", "}": depth = max(0, depth - 1)
            case ";" where !isQuoted && depth == 0:
                found.append(line[start..<i].trimmed)
                start = line.index(after: i)
            default: break
            }
        }
        return (found + [line[start...].trimmed]).filter { !$0.isEmpty }
    }

    // MARK: Statements

    private mutating func read(statement: Substring) {
        let (word, rest) = statement.firstWord
        switch word {
        case "subgraph": openGroup(rest)
        case "end" where rest.isEmpty: _ = open.popLast()
        case "direction" where open.isEmpty: chart.direction = Self.direction(rest)
        case "classDef", "class", "style": readLook(word, rest)
        case "direction", "click", "linkStyle", "accTitle", "accTitle:", "accDescr", "accDescr:", "title": break
        default: readChain(statement)
        }
    }

    private mutating func readLook(_ kind: Substring, _ text: Substring) {
        let (first, rest) = text.firstWord
        let names = first.split(separator: ",").map { String($0.trimmed) }
        switch kind {
        case "classDef": for name in names { classes[name] = Self.style(rest) }
        case "class": for id in names { worn[id, default: []].append(String(rest)) }
        default: for id in names { wear(Self.style(rest), on: id) }
        }
    }

    private mutating func openGroup(_ text: Substring) {
        guard chart.groups.count < MermaidFlowchart.groupLimit else { return }
        var scanner = MermaidScanner(text)
        let id = scanner.identifier() ?? ""
        let label = scanner.label()
        // `subgraph Two words` is a title without an identifier.
        let title = label?.text ?? (scanner.isAtEnd ? id : MermaidScanner.plain(text))
        groupIDs[label == nil && !scanner.isAtEnd ? title : id] = chart.groups.count
        chart.groups.append(.init(id: id, title: title, parent: open.last))
        open.append(chart.groups.count - 1)
    }

    /// `A[One] & B --> C -- words --> D`
    private mutating func readChain(_ text: Substring) {
        var scanner = MermaidScanner(text)
        guard var from = readNodes(&scanner) else { return }
        while let link = scanner.link() {
            guard let to = readNodes(&scanner) else { return }
            for a in from {
                for b in to where chart.edges.count < MermaidFlowchart.edgeLimit {
                    var edge = link
                    (edge.from, edge.to) = (a, b)
                    chart.edges.append(edge)
                }
            }
            from = to
        }
    }

    private mutating func readNodes(_ scanner: inout MermaidScanner) -> [String]? {
        var found: [String] = []
        repeat {
            guard let id = scanner.identifier() else { return found.isEmpty ? nil : found }
            let label = scanner.label()
            let name = scanner.className()
            // An edge may lead to a whole subgraph, which is a frame on the board and takes lines too.
            if label == nil, groupIDs[id] != nil {
                found.append(id)
                continue
            }
            guard note(id, label) else { return found.isEmpty ? nil : found }
            if let name { worn[id, default: []].append(name) }
            found.append(id)
        } while scanner.skip("&")
        return found
    }

    /// Adds the node, or what is new about it. `false` when there are too many.
    private mutating func note(_ id: String, _ label: MermaidScanner.Label?) -> Bool {
        let place = places[id] ?? chart.nodes.count
        if place == chart.nodes.count {
            guard chart.nodes.count < MermaidFlowchart.nodeLimit else { return false }
            places[id] = place
            chart.nodes.append(.init(id: id, text: id))
        }
        if let label { (chart.nodes[place].text, chart.nodes[place].shape) = (label.text, label.shape) }
        if chart.nodes[place].group == nil { chart.nodes[place].group = open.last }
        return true
    }

    // MARK: Looks

    /// `fill:#f9f,stroke:#333,stroke-width:4px`
    private static func style(_ text: Substring) -> Style {
        var style = Style()
        for part in text.split(separator: ",") {
            let pair = part.split(separator: ":", maxSplits: 1).map(\.trimmed)
            guard pair.count == 2, let color = RGBA(cssHex: String(pair[1])) else { continue }
            switch pair[0] {
            case "fill": style.fill = color
            case "stroke": style.stroke = color
            case "color": style.color = color
            default: break
            }
        }
        return style
    }

    private mutating func wear(_ style: Style, on id: String) {
        guard let place = places[id] else { return }
        chart.nodes[place].fill = style.fill ?? chart.nodes[place].fill
        chart.nodes[place].stroke = style.stroke ?? chart.nodes[place].stroke
        chart.nodes[place].color = style.color ?? chart.nodes[place].color
    }
}

extension StringProtocol {
    var trimmed: Substring {
        let start = firstIndex { !$0.isWhitespace } ?? endIndex
        let end = lastIndex { !$0.isWhitespace }.map(index(after:)) ?? start
        return Substring(self[start..<end])
    }
}

private extension Substring {
    var firstWord: (word: Self, rest: Self) {
        let end = firstIndex(where: \.isWhitespace) ?? endIndex
        return (self[..<end], self[end...].trimmed)
    }
}
