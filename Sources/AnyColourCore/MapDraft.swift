import Foundation

/// A knowledge map while its text is being changed: which name stands for which item, so that everything the text
/// says nothing new about stays as it is.
public struct MapDraft: Sendable {
    public internal(set) var map: KnowledgeMap
    /// What the map says as it is on the board.
    public let text: KnowledgeText
    private let nodeIDs: [UUID]
    private let lineIDs: [UUID]

    /// For a new map.
    init() { self.init(KnowledgeMap(nodes: [], lines: [])) }

    init(_ map: KnowledgeMap) {
        // As they are read, so that the text is in an order people expect.
        let nodes = TidyLayout.readingRows(map.nodes.map(\.bounds)).joined().map { map.nodes[$0] }
        let place = Dictionary(uniqueKeysWithValues: nodes.enumerated().map { ($1.id, $0) })
        let lines = map.lines.filter { $0.ends.map { place[$0.from] != nil && place[$0.to] != nil } == true }
            .sorted { a, b in (place[a.ends?.from ?? a.id] ?? 0) < (place[b.ends?.from ?? b.id] ?? 0) }
        (self.map, nodeIDs, lineIDs) = (map, nodes.map(\.id), lines.map(\.id))
        text = KnowledgeText(
            nodes: Self.named(nodes), facts: lines.compactMap { Self.fact($0, place) })
    }

    public var isNew: Bool { map.isEmpty }

    /// Names with a number where several nodes have the same words.
    private static func named(_ nodes: [Item]) -> [KnowledgeText.Node] {
        let words = nodes.map { $0.text.split(whereSeparator: \.isWhitespace).joined(separator: " ") }
        let counts = Dictionary(grouping: words) { $0.lowercased() }.mapValues(\.count)
        var used: [String: Int] = [:]
        return zip(nodes, words).map { node, words in
            let key = words.lowercased()
            used[key, default: 0] += 1
            let tag = words.isEmpty || (counts[key] ?? 1) > 1 ? used[key].map(String.init) : nil
            return KnowledgeText.Node(name: KnowledgeText.Name(words, tag), kind: node.meta.mapPart?.node)
        }
    }

    private static func fact(_ item: Item, _ place: [UUID: Int]) -> KnowledgeText.Fact? {
        guard case .connector(let line) = item.content, let ends = item.ends, let from = place[ends.from],
            let to = place[ends.to]
        else { return nil }
        let isTurned = line.start.arrow && !line.end.arrow
        let label = (line.label ?? "").split(whereSeparator: \.isWhitespace).joined(separator: " ")
        return KnowledgeText.Fact(
            from: isTurned ? to : from, to: isTurned ? from : to, label: label, kind: item.lineKind,
            arrow: line.start.arrow || line.end.arrow, backArrow: line.start.arrow && line.end.arrow)
    }

    // MARK: What the new text makes of it

    /// The map as `next` says. Nodes that are there already keep their place, and everything about them that is not
    /// said to be different; new ones find a place around them.
    public func result(_ next: KnowledgeText, theme: MapTheme?, biggerHubs: Bool) -> KnowledgeMap {
        let look = theme ?? map.theme ?? .earth
        let nodes = result(nodes: next, look)
        let lines = result(lines: next, nodes, look)
        var made = KnowledgeMap(nodes: nodes, lines: lines)
        if let theme, theme != map.theme || isNew { made.dress(as: theme) }
        let known = Set(nodeIDs)
        if isNew || made.nodes.contains(where: { !known.contains($0.id) }) {
            return made.arranged(biggerHubs: biggerHubs) {
                !known.contains($0.id)
            } isFixed: {
                known.contains($0.id)
            }
        }
        let before = Dictionary(uniqueKeysWithValues: map.lines.map { ($0.id, $0) })
        if lines.count != map.lines.count || lines.contains(where: { before[$0.id] != $0 }) { made.route() }
        return made
    }

    private func result(nodes next: KnowledgeText, _ look: MapTheme) -> [Item] {
        let known = Dictionary(uniqueKeysWithValues: map.nodes.map { ($0.id, $0) })
        let sources = matches(next)
        return next.nodes.enumerated().map { i, node in
            guard let old = sources[i], var item = known[nodeIDs[old]] else {
                return look.makeNode(node.name.words, node.kind ?? .item, at: .zero, id: UUID())
            }
            let before = text.nodes[old]
            if before.name.words != node.name.words {
                item.content.richText?.setText(node.name.words)
                item.growToFit()
            }
            if (before.kind ?? .item) != (node.kind ?? .item) {
                (item.meta.mapPart?.look ?? look).dress(&item, as: node.kind ?? .item)
            }
            return item
        }
    }

    /// For each new node, the place of the old one that it is. Those with new words are known by their order.
    private func matches(_ next: KnowledgeText) -> [Int?] {
        var places: [String: Int] = [:]
        for (i, node) in text.nodes.enumerated() { places[node.name.key] = i }
        var found = next.nodes.map { places[$0.name.key] }
        let taken = Set(found.compactMap(\.self))
        var lost = text.nodes.indices.filter { !taken.contains($0) }
        // One that has got a namesake, or lost its last.
        for i in next.nodes.indices where found[i] == nil {
            guard let at = lost.firstIndex(where: { text.nodes[$0].name.sameWords == next.nodes[i].name.sameWords })
            else { continue }
            found[i] = lost.remove(at: at)
        }
        let new = next.nodes.indices.filter { found[$0] == nil }
        // Which of several is which is only clear when they are as many as before, or by what they are joined to.
        if lost.count == new.count {
            for (a, b) in zip(new, lost) { found[a] = b }
        } else {
            for old in lost {
                let around = text.neighbours(of: old).map(Optional.some)
                let likely = next.nodes.indices.filter { i in
                    found[i] == nil && next.neighbours(of: i).contains { around.contains(found[$0]) }
                }
                if let first = likely.first { found[first] = old }
            }
        }
        return found
    }

    private func result(lines next: KnowledgeText, _ nodes: [Item], _ look: MapTheme) -> [Item] {
        let known = Dictionary(uniqueKeysWithValues: map.lines.map { ($0.id, $0) })
        let ids = nodes.map(\.id)
        var left = Dictionary(grouping: text.facts.indices) {
            [nodeIDs[text.facts[$0].from], nodeIDs[text.facts[$0].to]]
        }
        var kept = [Item?](repeating: nil, count: next.facts.count)
        // Those that say the same first, and then those that at least join the same two.
        for isExact in [true, false] {
            for (i, fact) in next.facts.enumerated() where kept[i] == nil {
                let pair = [ids[fact.from], ids[fact.to]]
                guard let choice = left[pair]?.firstIndex(where: { !isExact || says(fact, as: text.facts[$0]) }),
                    let old = left[pair]?.remove(at: choice), var item = known[lineIDs[old]]
                else { continue }
                if !isExact { change(&item, from: text.facts[old], to: fact, look) }
                kept[i] = item
            }
        }
        return next.facts.enumerated().map { i, fact in kept[i] ?? make(fact, ids, look) }
    }

    private func says(_ a: KnowledgeText.Fact, as b: KnowledgeText.Fact) -> Bool {
        (a.label, a.kind, a.arrow, a.backArrow) == (b.label, b.kind, b.arrow, b.backArrow)
    }

    private func change(
        _ item: inout Item, from old: KnowledgeText.Fact, to new: KnowledgeText.Fact, _ look: MapTheme
    ) {
        guard case .connector(var line) = item.content else { return }
        if old.label != new.label { line.label = new.label.isEmpty ? nil : new.label }
        if (old.arrow, old.backArrow) != (new.arrow, new.backArrow) {
            let isTurned = line.start.arrow && !line.end.arrow
            (line.start.arrow, line.end.arrow) =
                isTurned ? (new.arrow, new.backArrow) : (new.backArrow, new.arrow)
        }
        item.content = .connector(line)
        if old.kind != new.kind { (item.meta.mapPart?.look ?? look).dress(&item, as: new.kind) }
    }

    private func make(_ fact: KnowledgeText.Fact, _ ids: [UUID], _ look: MapTheme) -> Item {
        var item = look.makeLine(
            fact.kind, from: Connector.End(item: ids[fact.from], point: .zero, arrow: fact.backArrow),
            to: Connector.End(item: ids[fact.to], point: .zero, arrow: fact.arrow), id: UUID())
        if case .connector(var line) = item.content, !fact.label.isEmpty {
            line.label = fact.label
            item.content = .connector(line)
        }
        return item
    }
}

private extension KnowledgeText {
    func neighbours(of node: Int) -> [Int] {
        facts.compactMap { $0.from == node ? $0.to : $0.to == node ? $0.from : nil }
    }
}

extension Item {
    /// Makes a round node larger if its words have outgrown it. One that somebody made large stays so.
    mutating func growToFit() {
        guard let part = meta.mapPart, isRound else { return }
        let (size, box) = (part.look.diameter(for: text, part.node), frame)
        let (width, height) = (max(box.width, size), max(box.height, size))
        frame = Rect(x: box.midX - width / 2, y: box.midY - height / 2, width: width, height: height)
    }
}

extension MapDraft {
    /// The same draft with everything as it is on the board now.
    func refreshed(from board: Board) -> Self {
        let now = Dictionary(board.items.map { ($0.id, $0) }) { a, _ in a }
        var next = self
        next.map = KnowledgeMap(
            nodes: map.nodes.map { now[$0.id] ?? $0 }, lines: map.lines.map { now[$0.id] ?? $0 })
        return next
    }
}
