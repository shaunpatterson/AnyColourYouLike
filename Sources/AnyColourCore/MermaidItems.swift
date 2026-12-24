import Foundation

/// A flowchart as things on a board that can be moved and changed: shapes, lines that stay attached, and frames.
public extension MermaidFlowchart {
    /// The chart, back to front, with its top left corner at the origin.
    func items() -> [Item] {
        var maker = MermaidMaker(self)
        return maker.make()
    }
}

/// Lays the chart out from the inside: what is in a subgraph takes up one box among the nodes around it.
private struct MermaidMaker {
    private enum Part: Hashable { case node(Int), group(Int) }

    private static let padding = 28.0
    /// Between layers, and more where words have to fit on the lines.
    private static let layerGap = (plain: 64.0, worded: 100.0)
    private static let thick = 4.0

    private let chart: MermaidFlowchart
    private var shapes: [Item]
    private var frames: [Item]
    /// The nodes and subgraphs directly in each subgraph, and last those in none.
    private var parts: [[Part]]
    private var names: [String: Part] = [:]

    init(_ chart: MermaidFlowchart) {
        self.chart = chart
        shapes = chart.nodes.map { Item(content: .shape(MermaidShape.shape(for: $0))) }
        frames = chart.groups.map {
            Item(content: .shape(Editor.frame(Rect(x: 0, y: 0, width: 0, height: 0), titled: $0.title)))
        }
        parts = [[Part]](repeating: [], count: chart.groups.count + 1)
        for (i, group) in chart.groups.enumerated() {
            parts[group.parent ?? chart.groups.count].append(.group(i))
            names[group.id] = .group(i)
        }
        for (i, node) in chart.nodes.enumerated() {
            parts[node.group ?? chart.groups.count].append(.node(i))
            names[node.id] = .node(i)
        }
    }

    mutating func make() -> [Item] {
        _ = layOut(chart.groups.count)
        let lines = chart.edges.filter { !$0.isHidden }.compactMap { edge -> Item? in
            guard let from = names[edge.from].map(item), let to = names[edge.to].map(item), from.id != to.id
            else { return nil }
            return Item(content: .connector(Self.line(for: edge, from: from, to: to)))
        }
        for (i, group) in chart.groups.enumerated() { frames[i].meta.container = group.parent.map { frames[$0].id } }
        for (i, node) in chart.nodes.enumerated() { shapes[i].meta.container = node.group.map { frames[$0].id } }
        // A subgraph with nothing in it has nothing to show, unless a line leads there.
        let joined = Set(lines.flatMap(\.joined))
        let shown = frames.enumerated().filter { !parts[$0.offset].isEmpty || joined.contains($0.element.id) }
            .map(\.element)
        return shown + lines + shapes
    }

    private var gap: Double {
        chart.edges.contains { !$0.text.isEmpty } ? Self.layerGap.worded : Self.layerGap.plain
    }

    private static func line(for edge: MermaidFlowchart.Edge, from: Item, to: Item) -> Connector {
        var line = Connector(
            start: .init(item: from.id, point: from.frame.center, arrow: edge.startArrow),
            end: .init(item: to.id, point: to.frame.center, arrow: edge.endArrow),
            color: MermaidShape.stroke, lineWidth: edge.isThick ? thick : 2)
        if edge.isDotted { line.dash = .dashed }
        if !edge.text.isEmpty { line.label = edge.text }
        return line
    }

    private func item(_ part: Part) -> Item {
        switch part {
        case .node(let i): shapes[i]
        case .group(let i): frames[i]
        }
    }

    /// Sets out what is in a subgraph, from its top left corner, and returns how large that is.
    private mutating func layOut(_ group: Int) -> Rect {
        let here = parts[group]
        let boxes = here.map { part -> Rect in
            switch part {
            case .node(let i): return shapes[i].frame
            case .group(let i):
                let inner = layOut(i)
                return Rect(
                    x: 0, y: 0, width: inner.width + 2 * Self.padding,
                    height: inner.height + 2 * Self.padding + FrameTitle.room)
            }
        }
        let places = Dictionary(uniqueKeysWithValues: here.enumerated().map { ($1, $0) })
        let edges = chart.edges.compactMap { edge -> (from: Int, to: Int)? in
            guard let from = place(of: edge.from, among: places),
                let to = place(of: edge.to, among: places), from != to
            else { return nil }
            return (from, to)
        }
        let layout = LayeredLayout(boxes, edges: edges, direction: chart.direction, layerGap: gap)
        for (part, box) in zip(here, layout.frames) { move(part, to: box) }
        return layout.size
    }

    /// Which of the parts here a node or subgraph is, or is in.
    private func place(of name: String, among places: [Part: Int]) -> Int? {
        var part = names[name]
        while let current = part {
            if let place = places[current] { return place }
            let around: Int? =
                switch current {
                case .node(let i): chart.nodes[i].group
                case .group(let i): chart.groups[i].parent
                }
            part = around.map(Part.group)
        }
        return nil
    }

    private mutating func move(_ part: Part, to box: Rect) {
        switch part {
        case .node(let i): shapes[i].frame = box
        case .group(let i):
            let top = FrameTitle.room
            frames[i].frame = Rect(x: box.x, y: box.y + top, width: box.width, height: box.height - top)
            shift(
                contentsOf: i, by: Point(x: box.x, y: box.y) + Point(x: Self.padding, y: Self.padding + FrameTitle.room)
            )
        }
    }

    private mutating func shift(contentsOf group: Int, by step: Point) {
        for part in parts[group] {
            switch part {
            case .node(let i): shapes[i].frame = shapes[i].frame.offsetBy(step)
            case .group(let i):
                frames[i].frame = frames[i].frame.offsetBy(step)
                shift(contentsOf: i, by: step)
            }
        }
    }
}
