import Foundation

private enum Metrics {
    static let width = 160.0
    static let height = 56.0
    static let columnGap = 64.0
    static let rowGap = 20.0
    static let fill = RGBA(r: 0.84, g: 0.91, b: 1)
}

/// Mind maps are ordinary items: a connector running from one boxed item to another makes the second its child.
public extension Editor {
    /// Adds a node to the right of `id`, below its other children, and selects it.
    /// Returns `nil` if `id` is not an editable boxed item.
    @discardableResult
    func addMindMapChild(of id: UUID) -> UUID? {
        let map = MindMap(board)
        guard let parent = map.nodes[id], board.isEditable(parent) else { return nil }
        let lowest = map.links[id]?.compactMap { map.nodes[$0]?.bounds.maxY }.max()
        let corner = Point(
            x: parent.bounds.maxX + Metrics.columnGap,
            y: lowest.map { $0 + Metrics.rowGap } ?? parent.bounds.midY - Metrics.height / 2)
        return addNode(under: parent, at: map.clearSpot(from: corner, parent: parent), styledAfter: parent)
    }

    /// Adds a node below `id` with the same parent, and selects it.
    /// Returns `nil` if `id` has no parent, as for the root, or the parent is not editable.
    @discardableResult
    func addMindMapSibling(of id: UUID) -> UUID? {
        let map = MindMap(board)
        guard let node = map.nodes[id], let parent = map.parents[id].flatMap({ map.nodes[$0] }),
            board.isEditable(parent)
        else { return nil }
        let corner = Point(x: node.bounds.minX, y: node.bounds.maxY + Metrics.rowGap)
        return addNode(under: parent, at: map.clearSpot(from: corner, parent: parent), styledAfter: node)
    }

    /// Lays out everything reachable from `root` as a tree growing rightwards, without overlaps.
    /// The root stays where it is, as do locked items.
    func tidyMindMap(from root: UUID) {
        let offsets = MindMap(board).layout(from: root) { board.isEditable($0) }
        guard !offsets.isEmpty else { return }
        change { board in
            for i in board.items.indices {
                guard let offset = offsets[board.items[i].id] else { continue }
                board.items[i].frame = board.items[i].frame.offsetBy(offset)
            }
        }
    }
}

private extension Editor {
    func addNode(under parent: Item, at frame: Rect, styledAfter model: Item) -> UUID {
        var shape = Shape(
            kind: .roundedRectangle, frame: frame, fill: Metrics.fill, textStyle: TextStyle(alignment: .center))
        switch model.content {
        case .shape(let v):
            (shape.fill, shape.stroke, shape.lineWidth, shape.textStyle) = (v.fill, v.stroke, v.lineWidth, v.textStyle)
        case .sticky(let v): shape.fill = v.color
        default: break
        }
        let meta = ItemMeta(layer: parent.meta.layer)
        let child = Item(content: .shape(shape), meta: meta)
        let link = Connector(
            start: Connector.End(item: parent.id, point: parent.bounds.center),
            end: Connector.End(item: child.id, point: frame.center), route: .curved, color: .gray)
        change { board in
            board.items.append(Item(content: .connector(link), meta: meta))
            board.items.append(child)
        }
        selection = [child.id]
        return child.id
    }
}

/// The boxed items on show, and the parent to child links that the connectors between them make.
private struct MindMap {
    private(set) var nodes: [UUID: Item] = [:]
    private(set) var links: [UUID: [UUID]] = [:]
    /// The first parent of each node that has any.
    private(set) var parents: [UUID: UUID] = [:]

    init(_ board: Board) {
        let visible = board.visibleItems
        for item in visible {
            switch item.content {
            case .ink, .connector: break
            default: nodes[item.id] = item
            }
        }
        for item in visible {
            guard case .connector(let c) = item.content, let from = c.start.item, let to = c.end.item, from != to,
                nodes[from] != nil, nodes[to] != nil
            else { continue }
            links[from, default: []].append(to)
            if parents[to] == nil { parents[to] = from }
        }
    }

    /// A node-sized rectangle at `corner`, moved down until it covers nothing.
    /// Things the parent sits on, such as a backdrop, are not in the way.
    func clearSpot(from corner: Point, parent: Item) -> Rect {
        var spot = Rect(x: corner.x, y: corner.y, width: Metrics.width, height: Metrics.height)
        let under = parent.bounds
        let obstacles = nodes.values.filter { $0.id == parent.id || !$0.bounds.encloses(under) }
            .map(\.bounds)
            .sorted { $0.minY < $1.minY }
        // Top to bottom, so moving below one obstacle never lands on an earlier one.
        for other in obstacles where spot.insetBy(-Metrics.rowGap / 2).intersects(other) {
            spot.y = other.maxY + Metrics.rowGap
        }
        return spot
    }

    /// How far each node must move so that every subtree has a horizontal band to itself.
    func layout(from root: UUID, movable: (Item) -> Bool) -> [UUID: Point] {
        guard nodes[root] != nil else { return [:] }
        let (order, children) = tree(from: root)
        var bands: [UUID: Double] = [:]
        func stacked(_ ids: [UUID]) -> Double {
            ids.reduce(Double(max(0, ids.count - 1)) * Metrics.rowGap) { $0 + (bands[$1] ?? 0) }
        }
        for id in order.reversed() {
            bands[id] = max(nodes[id]?.bounds.height ?? 0, stacked(children[id] ?? []))
        }
        var placed: [UUID: Rect] = [:]
        var offsets: [UUID: Point] = [:]
        for id in order {
            guard let parent = placed[id] ?? nodes[id]?.bounds, let branch = children[id] else { continue }
            var top = parent.midY - stacked(branch) / 2
            for child in branch {
                guard let node = nodes[child], let band = bands[child] else { continue }
                var rect = node.bounds
                if movable(node) {
                    (rect.x, rect.y) = (parent.maxX + Metrics.columnGap, top + (band - rect.height) / 2)
                    offsets[child] = Point(x: rect.x - node.bounds.x, y: rect.y - node.bounds.y)
                }
                placed[child] = rect
                top += band + Metrics.rowGap
            }
        }
        return offsets
    }

    /// Nodes reachable from `root`, parents before children. Each is taken once, so loops end.
    /// Children keep their top to bottom order.
    private func tree(from root: UUID) -> (order: [UUID], children: [UUID: [UUID]]) {
        var order = [root]
        var seen: Set = [root]
        var children: [UUID: [UUID]] = [:]
        var next = 0
        while next < order.count {
            let id = order[next]
            next += 1
            let branch = (links[id] ?? []).filter { seen.insert($0).inserted }
                .sorted { (nodes[$0]?.bounds.midY ?? 0) < (nodes[$1]?.bounds.midY ?? 0) }
            children[id] = branch
            order += branch
        }
        return (order, children)
    }
}

private extension Rect {
    func encloses(_ other: Self) -> Bool {
        minX <= other.minX && minY <= other.minY && maxX >= other.maxX && maxY >= other.maxY
    }
}
