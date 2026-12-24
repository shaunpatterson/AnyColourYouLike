import AnyColourCore
import Foundation

/// Flowcharts as text: whatever somebody pastes, and a board on its way out and back.
@MainActor
enum MermaidTarget {
    static func mermaid(_ choices: Choices, _ folder: URL) async throws {
        if choices.below(2) == 0 {
            let board = choices.board(atMost: 10)
            choices.note("a board")
            try thereAndBack(relabelled(board, choices).items)
            return
        }
        var text = written(choices)
        if choices.once(in: 3) { text = choices.damagedBytes(Data(text.utf8)).text }
        choices.note(text)
        guard let chart = MermaidFlowchart(text) else { return }
        let items = chart.items()
        try isLaidOut(items, chart)
        let editor = Editor(board: Board(title: ""))
        editor.change { $0.items.append(contentsOf: items) }
        try Checks.canBeRead(editor.board, "as imported")
        try Checks.isSettled(editor, "as imported")
        try await Checks.survivesSaving(editor.board, choices, in: folder)
        try thereAndBack(editor.board.items)
    }

    // MARK: On the board

    private static func isLaidOut(_ items: [Item], _ chart: MermaidFlowchart) throws {
        let boxes = items.filter { !$0.isConnector }
        let ids = Set(boxes.map(\.id))
        let nodes = boxes.filter { !$0.isContainer }
        try require(nodes.map(\.text) == chart.nodes.map(\.text), "a node is missing or has other words")
        for case .connector(let line) in items.map(\.content) {
            let ends = [line.start.item, line.end.item].compactMap(\.self)
            try require(ends.count == 2 && ids.isSuperset(of: ends), "a line leads to something that is not there")
        }
        let frames = Dictionary(uniqueKeysWithValues: boxes.filter(\.isContainer).map { ($0.id, $0.frame) })
        for item in boxes {
            guard let home = item.meta.container else { continue }
            let holds = frames[home]?.encloses(item.frame) == true
            try require(holds, "a frame does not hold what is in it")
        }
        for (_, siblings) in Dictionary(grouping: boxes, by: \.meta.container) {
            for (i, item) in siblings.enumerated() {
                let isApart = siblings[(i + 1)...].allSatisfy { !$0.frame.intersects(item.frame) }
                try require(isApart, "two boxes lie on each other")
            }
        }
    }

    // MARK: Out and in again

    private static func thereAndBack(_ items: [Item]) throws {
        guard let sent = MermaidFlowchart(describing: items) else { return }
        // A chart of nothing but frames is none to the reader.
        guard !sent.nodes.isEmpty else { return }
        guard let read = MermaidFlowchart(sent.text) else { throw Broken("cannot read its own Mermaid: \(sent.text)") }
        let (before, after) = (Self.summary(of: sent), Self.summary(of: read))
        for (one, other) in zip(before, after) {
            try require(one == other, "Mermaid came back different: “\(one)” as “\(other)”")
        }
        try require(before.count == after.count, "Mermaid came back with \(after.count) of \(before.count) parts")
    }

    /// All that the text can hold, in an order that does not depend on how it is written.
    private static func summary(of chart: MermaidFlowchart) -> [String] {
        func name(_ group: Int?) -> String { group.map { chart.groups[$0].id } ?? "none" }
        let nodes = chart.nodes.map { node in
            "node \(node.id) in \(name(node.group)), \(node.shape), \(hex(node.fill)): \(words(node.text))"
        }
        let groups = chart.groups.map { "group \($0.id) in \(name($0.parent)): \(words($0.title))" }
        let edges = chart.edges.map { edge in
            "edge \(edge.from) \(edge.to) \(edge.startArrow) \(edge.endArrow) \(edge.isDotted) "
                + "\(edge.isThick && !edge.isDotted): \(words(edge.text))"
        }
        return ["direction \(chart.direction)"] + nodes.sorted() + groups.sorted() + edges
    }

    /// There is one kind of line break, and no text is endless.
    private static func words(_ text: String) -> String {
        let lines = text.split(omittingEmptySubsequences: false, whereSeparator: \.isNewline)
        return String(lines.joined(separator: "\n").prefix(2_000))
    }

    private static func hex(_ color: RGBA?) -> String {
        guard let color else { return "no color" }
        return [color.r, color.g, color.b].map { "\(Int((min(max($0, 0), 1) * 255).rounded()))" }.joined(separator: " ")
    }

    // MARK: Samples

    /// What means something in Mermaid, in the words of a board.
    private static let signs = [
        "|", "\"", "`", "**", "#", "#quot;", "&lt;", "#35;", "\\n", "<br/>", "]", "-->", ";", "&", " ", "word", "\r\n",
        "\u{2028}", "end", "%%",
    ]

    private static func relabelled(_ board: Board, _ choices: Choices) -> Board {
        var board = board
        for i in board.items.indices where choices.once(in: 2) {
            var words = choices.several(upTo: 6) { _ in choices.pick(signs) }.joined()
            if choices.once(in: 30) { words += String(repeating: "long ", count: 500) }
            switch board.items[i].content {
            case .connector(var line):
                line.label = words
                board.items[i].content = .connector(line)
            case .sticky(var note):
                note.text = words
                board.items[i].content = .sticky(note)
            case .shape(var shape):
                shape.text = words
                board.items[i].content = .shape(shape)
            default: break
            }
        }
        return board
    }

    private static func written(_ choices: Choices) -> String {
        let header = choices.pick(["graph TD", "flowchart LR", "graph", "flowchart BT;", "flowchart-elk RL"])
        let lines = choices.several(upTo: 24) { _ in statement(choices) }
        let text = ([header] + lines).joined(separator: choices.once(in: 8) ? ";" : "\n")
        return choices.once(in: 6) ? "```mermaid\n---\ntitle: a\n---\n%% note\n\(text)\n```" : text
    }

    private static func statement(_ choices: Choices) -> String {
        switch choices.below(9) {
        case 0: "subgraph \(name(choices))\(choices.pick(["", " [A title]", " and more"]))"
        case 1: "end"
        case 2: "style \(name(choices)) fill:#\(choices.pick(["f9f", "ff000080", "zzz"])),stroke:#333"
        case 3: "classDef \(name(choices)) fill:#9f6,color:#fff"
        case 4: "class \(name(choices)),\(name(choices)) \(name(choices))"
        case 5: choices.pick(["direction LR", "click A \"x\"", "linkStyle 0 stroke:red", "%% nothing"])
        default: chain(choices)
        }
    }

    private static func chain(_ choices: Choices) -> String {
        let links = [
            " --> ", "---", " -- some words --> ", " -.-> ", " ==>|yes| ", " <--> ", " ~~~ ", " --x ", " o--o ",
            " -->|\"a | b\"| ", " & ", " -- ", "-->|",
        ]
        let rest = choices.several(upTo: 5) { _ in choices.pick(links) + node(choices) }
        return node(choices) + rest.joined()
    }

    private static func node(_ choices: Choices) -> String {
        let brackets = [
            ("", ""), ("[", "]"), ("(", ")"), ("([", "])"), ("[[", "]]"), ("[(", ")]"), ("((", "))"), ("{", "}"),
            ("{{", "}}"), ("[/", "/]"), ("[\\", "/]"), (">", "]"), ("(((", ")))"), ("[", ")"),
        ]
        let (open, close) = choices.pick(brackets)
        guard !open.isEmpty else { return name(choices) + choices.pick(["", ":::A"]) }
        let words = choices.pick(["Step", "\"in quotes ]\"", "a<br/>b", "", "\"", "é 日本", "`**bold**`"])
        return name(choices) + open + words + close
    }

    private static func name(_ choices: Choices) -> String {
        choices.pick(["A", "B", "C", "D", "a-b", "c.d", "end", "g1", "n1", "x"])
    }
}
