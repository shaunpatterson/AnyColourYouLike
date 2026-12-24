import Foundation

/// Things on a board and the lines between them, seen as a knowledge map. Whatever has room for a name can be a node.
public struct KnowledgeMap: Sendable {
    /// In the order of the board, back to front.
    public internal(set) var nodes: [Item] = []
    /// Those that join two of the nodes.
    public internal(set) var lines: [Item] = []

    public var isEmpty: Bool { nodes.isEmpty }
    var ids: Set<UUID> { Set((nodes + lines).map(\.id)) }

    /// The theme that most of it has. `nil` when nothing has one.
    public var theme: MapTheme? {
        let parts = (nodes + lines).compactMap(\.meta.mapPart)
        let counts = Dictionary(grouping: parts, by: \.theme).mapValues(\.count)
        return counts.max { ($0.value, $1.key) < ($1.value, $0.key) }.flatMap { MapTheme.named($0.key) }
    }

    init(nodes: [Item], lines: [Item]) { (self.nodes, self.lines) = (nodes, lines) }

    /// What is selected and the lines between it. With one thing selected, or a line, all that hangs together with it.
    init(_ board: Board, around selection: Set<UUID>) {
        let visible = board.visibleItems
        let all = Dictionary(visible.filter(\.canBeNode).map { ($0.id, $0) }) { a, _ in a }
        let links = visible.compactMap { item in item.ends.map { (item: item, from: $0.from, to: $0.to) } }
            .filter { all[$0.from] != nil && all[$0.to] != nil }
        var kept = selection.filter { all[$0] != nil }
        if kept.count < 2 {
            for link in links where selection.contains(link.item.id) { kept.formUnion([link.from, link.to]) }
            kept = Self.joined(to: kept, links.map { ($0.from, $0.to) })
        }
        // What is locked cannot be selected with the rest, but has to be kept clear of.
        for link in links where kept.contains(link.from) != kept.contains(link.to) {
            for id in [link.from, link.to] where all[id].map(board.isEditable) == false { kept.insert(id) }
        }
        // A file can hold two things with one identifier.
        var seen: Set<UUID> = []
        nodes = visible.filter { $0.canBeNode && kept.contains($0.id) && seen.insert($0.id).inserted }
        lines = links.filter { kept.contains($0.from) && kept.contains($0.to) }.map(\.item)
            .filter { seen.insert($0.id).inserted }
    }

    private static func joined(to start: Set<UUID>, _ links: [(UUID, UUID)]) -> Set<UUID> {
        var near: [UUID: [UUID]] = [:]
        for (a, b) in links {
            near[a, default: []].append(b)
            near[b, default: []].append(a)
        }
        var (found, queue) = (start, Array(start))
        while let id = queue.popLast() {
            for other in near[id] ?? [] where found.insert(other).inserted { queue.append(other) }
        }
        return found
    }

    // MARK: Setting it out

    /// The map with every node in a good place, but for those `isFixed` says no to.
    /// Where one that `isNew` lies says nothing. With `biggerHubs` a node grows with the number of its lines.
    func arranged(
        biggerHubs: Bool, isNew: (Item) -> Bool, isFixed: (Item) -> Bool
    ) -> Self {
        var next = self
        if biggerHubs { next.growHubs(isFixed) }
        let place = Dictionary(uniqueKeysWithValues: nodes.enumerated().map { ($1.id, $0) })
        let edges = lines.compactMap { line -> SpringLayout.Edge? in
            guard case .connector(let connector) = line.content, let ends = line.ends, let from = place[ends.from],
                let to = place[ends.to]
            else { return nil }
            return SpringLayout.Edge(from: from, to: to, label: WordFit.width(of: connector.label ?? "", size: 13))
        }
        let layout = SpringLayout(
            next.nodes.map { node in
                SpringLayout.Node(box: node.bounds, isFixed: isFixed(node), isPlaced: !isNew(node))
            }, edges)
        for (i, center) in layout.places.enumerated() where !isFixed(next.nodes[i]) {
            next.nodes[i].frame = next.nodes[i].frame.offsetBy(center - next.nodes[i].bounds.center)
        }
        next.route()
        return next
    }

    private mutating func growHubs(_ isFixed: (Item) -> Bool) {
        var degrees: [UUID: Int] = [:]
        for ends in lines.compactMap(\.ends) { for id in [ends.from, ends.to] { degrees[id, default: 0] += 1 } }
        for i in nodes.indices where nodes[i].isRound && !isFixed(nodes[i]) {
            guard let part = nodes[i].meta.mapPart else { continue }
            let usual = part.look.diameter(for: nodes[i].text, part.node)
            let size = usual * (1 + min(0.7, 0.12 * Double(max(0, (degrees[nodes[i].id] ?? 0) - 2))))
            let middle = nodes[i].frame.center
            nodes[i].frame = Rect(x: middle.x - size / 2, y: middle.y - size / 2, width: size, height: size)
        }
    }

    /// Bends lines where that helps. Those that somebody gave a route with corners or level ends keep it.
    mutating func route() {
        var routing = LineRouting(nodes)
        let bends = routing.bends(
            of: lines.compactMap { item in
                guard case .connector(let line) = item.content, let ends = item.ends,
                    line.route == .straight || line.bend != nil
                else { return nil }
                return LineRouting.Line(id: item.id, from: ends.from, to: ends.to, label: line.label ?? "")
            })
        for i in lines.indices {
            guard let bend = bends[lines[i].id], case .connector(var line) = lines[i].content else { continue }
            (line.bend, line.route) = (bend, bend == nil ? .straight : .curved)
            lines[i].content = .connector(line)
        }
    }

    mutating func dress(as theme: MapTheme) {
        for i in nodes.indices { theme.dress(&nodes[i], as: nodes[i].meta.mapPart?.node ?? .item) }
        for i in lines.indices { theme.dress(&lines[i], as: lines[i].lineKind) }
    }
}

extension Item {
    /// Whether it can be a node, with a name of its own. The parts of a sequence diagram have places of their own.
    public var canBeNode: Bool {
        if meta.part != nil { return false }
        return switch content {
        case .shape(let shape): shape.container != true && shape.graph == nil && meta.cell == nil
        case .sticky, .text: meta.cell == nil
        default: false
        }
    }

    /// The two different things that a line joins.
    var ends: (from: UUID, to: UUID)? {
        guard case .connector(let line) = content, let from = line.start.item, let to = line.end.item, from != to
        else { return nil }
        return (from, to)
    }

    /// Whether it is a line that can have a kind.
    public var canBeMapLine: Bool { isConnector && meta.part == nil }

    /// The kind it has, or the one that it looks like.
    var lineKind: LineKind {
        if let part = meta.mapPart { return part.line }
        guard case .connector(let line) = content else { return .solid }
        return line.lineWidth >= 4 ? .strong : line.dash == .dashed || line.dash == .dotted ? .dashed : .solid
    }
}
