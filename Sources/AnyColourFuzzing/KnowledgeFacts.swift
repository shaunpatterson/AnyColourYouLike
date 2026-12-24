import AnyColourCore
import Foundation

/// Knowledge maps as somebody might type them, or paste them from anywhere.
extension TextTargets {
    private static let marks = [
        "->", "-->", "→", "--", "—", "---", "=>", "==>", "..>", "~>", "<-", "<->", " - ", " -knows-> ", " -- ", ",",
        "\t",
        ";", "#", "#1", "\"", "\"\"", ":", "Main: ", "detail:", "|", "-", "=", "…", " ", "\n", "\n", "\n",
    ]
    private static let names = ["Ann", "Ben", "Chunk", "chunk", "C#", "E1", "Smith-Jones", "日本", "👩‍👩‍👧", "main"]

    /// `old` with changes, or something new.
    static func facts(_ choices: Choices, from old: String) -> String {
        let made = choices.several(upTo: 40) { _ in
            choices.once(in: 9) ? choices.words() : choices.pick(choices.below(2) == 0 ? marks : names)
        }
        .joined(separator: choices.pick(["", " "]))
        let kept = old.split(separator: "\n").filter { _ in !choices.once(in: 4) }.joined(separator: "\n")
        return kept.isEmpty ? made : "\(kept)\n\(made)"
    }

    static func knowledge(_ choices: Choices, _: URL) throws {
        let typed = facts(choices, from: "")
        choices.note(typed)
        let read = KnowledgeText(typed)
        try require(read.problems.allSatisfy { $0.line > 0 && !$0.message.isEmpty }, "a problem without words")
        let again = KnowledgeText(read.written)
        try require(again.problems.isEmpty, "\(again.problems) with what was written: \(read.written)")
        try require(
            said(again) == said(read),
            "it reads otherwise once written: \(read.written), \(said(again)) and not \(said(read))")

        try isSpreadOut(read, choices)
    }

    /// Whether every name has a node of its own that lies on no other.
    private static func isSpreadOut(_ read: KnowledgeText, _ choices: Choices) throws {
        let controller = CanvasController(editor: Editor(board: Board(title: "")))
        controller.askForMap()
        guard let request = controller.mapRequest else { return }
        let hubs = choices.once(in: 2)
        controller.answer(request, with: read, theme: choices.pick(MapTheme.all), biggerHubs: hubs, in: nil)
        let map = controller.editor.knowledgeMap
        try require(map.nodes.count == read.nodes.count, "\(read.nodes.count) names, \(map.nodes.count) nodes")
        for (i, a) in map.nodes.enumerated() {
            for b in map.nodes[(i + 1)...] {
                let (p, q) = (a.bounds, b.bounds)
                let isApart = p.maxX <= q.minX || q.maxX <= p.minX || p.maxY <= q.minY || q.maxY <= p.minY
                try require(isApart, "two nodes lie on each other")
            }
        }
    }

    /// Everything a text says, whatever the order.
    private static func said(_ text: KnowledgeText) -> [String] {
        let keys = text.nodes.map { "\($0.name.words.lowercased())#\($0.name.tag?.lowercased() ?? "")" }
        let nodes = zip(keys, text.nodes).map { "\($0) is \($1.kind ?? .item)" }
        let facts = text.facts.map {
            "\(keys[$0.from]) to \(keys[$0.to]): \($0.label), \($0.kind), \($0.arrow), \($0.backArrow)"
        }
        return (nodes + facts).sorted()
    }
}
