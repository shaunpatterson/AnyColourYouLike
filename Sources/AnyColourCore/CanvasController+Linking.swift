import Foundation

/// A node being drawn out of another by its handle. The identifiers are those that the line and the node will have.
struct NodeLink {
    let source: UUID
    let line = UUID()
    let node = UUID()
    /// Whether it was the handle on the left.
    let isLeft: Bool
}

/// Drawing lines and new nodes out of the one that is selected.
public extension CanvasController {
    /// View points from the edge to the middle of a link handle: clear of the handles that resize.
    internal static let linkReach = 36.0
    /// Half of Apple's 44 point target.
    internal static let linkSlop = 22.0

    /// The one thing selected, if something can be drawn out of it.
    private var linkSource: Item? {
        guard tool == .select, !isReading, editor.selection.count == 1, let item = editor.selectedItems.first,
            item.canBeNode, editor.board.isEditable(item)
        else { return nil }
        return item
    }

    /// Where the handles to the left and the right of the selection sit, in view coordinates. None while something is
    /// typed or dragged.
    var linkHandles: [Point] {
        guard editingItem == nil, let box = linkSource?.bounds else { return [] }
        let (left, right) = (
            viewport.toView(Point(x: box.minX, y: box.midY)), viewport.toView(Point(x: box.maxX, y: box.midY))
        )
        return [Point(x: left.x - Self.linkReach, y: left.y), Point(x: right.x + Self.linkReach, y: right.y)]
    }

    /// The link handle at `view`, as its place in `linkHandles`.
    internal func linkHandle(at view: Point) -> Int? {
        linkHandles.firstIndex { $0.distance(to: view) <= Self.linkSlop }
    }

    internal func beginLink(at view: Point) -> Bool {
        guard !endsTyping, let handle = linkHandle(at: view), let source = linkSource else { return false }
        drag = .link(NodeLink(source: source.id, isLeft: handle == 0))
        return true
    }

    internal func dragLink(_ link: NodeLink, to p: Point) {
        guard let source = editor.item(link.source) else { return }
        linkPreview = outcome(of: link, from: source, at: p).items
    }

    /// Lets go: over a node it joins the two and asks for the words of the line, and over empty board it makes a new
    /// one and asks for its name. A tap on the handle finds a place for the new one by itself.
    internal func finishLink(_ link: NodeLink, at view: Point) {
        linkPreview = []
        guard let source = editor.item(link.source), editor.board.isEditable(source) else { return }
        if view.distance(to: downPoint) <= Self.tapSlop {
            addNode(from: source, link, at: clearPlace(beside: source, link))
            return
        }
        let p = viewport.toBoard(view)
        let made = outcome(of: link, from: source, at: p)
        guard let target = made.target else {
            if !made.items.isEmpty { addNode(from: source, link, at: snapped(p)) }
            return
        }
        editor.change { board in
            board.items.append(contentsOf: made.items)
            board.spreadLines(between: source.id, target)
        }
        editor.selection = [link.line]
        // The line is what is worked on, but going on from the new end is what comes next.
        (editingItem, afterLabel) = (link.line, target)
    }

    /// Adds a node joined to `id` where there is room, ready for its name. `nil` if nothing can be joined to it.
    @discardableResult
    func addConnectedNode(to id: UUID) -> UUID? {
        guard !isReading, let source = editor.item(id), source.canBeNode, editor.board.isEditable(source)
        else { return nil }
        editingItem = nil
        tool = .select
        guard source.meta.mapPart != nil else {
            let made = editor.addMindMapChild(of: id)
            editingItem = made
            return made
        }
        let link = NodeLink(source: id, isLeft: false)
        return addNode(from: source, link, at: clearPlace(beside: source, link))
    }

    @discardableResult
    private func addNode(from source: Item, _ link: NodeLink, at place: Point) -> UUID {
        let model = editor.board.habit(of: source)
        let node = newNode(from: source, model, at: place, id: link.node)
        let line = newLine(from: source, to: .init(item: link.node, point: place), model, id: link.line)
        editor.change { $0.items += [line, node] }
        editor.selection = [link.node]
        editingItem = link.node
        naming = NodeNaming(node: link.node, line: link.line)
        return link.node
    }

    // MARK: What comes of it

    private func outcome(of link: NodeLink, from source: Item, at p: Point) -> (items: [Item], target: UUID?) {
        let model = editor.board.habit(of: source)
        if let target = attachable(at: p), let item = editor.item(target) {
            guard target != source.id else { return ([], nil) }
            return (
                [newLine(from: source, to: .init(item: target, point: item.bounds.center), model, id: link.line)],
                target
            )
        }
        let node = newNode(from: source, model, at: snapped(p), id: link.node)
        let line = newLine(from: source, to: .init(item: node.id, point: node.bounds.center), model, id: link.line)
        return ([line, node], nil)
    }

    /// Like what others of its kind lead to, or else like the source.
    private func newNode(from source: Item, _ model: Board.Habit?, at center: Point, id: UUID) -> Item {
        if let part = source.meta.mapPart {
            var node = part.look.makeNode("", model?.target ?? part.node.next, at: center, id: id)
            node.meta.layer = source.meta.layer
            return node
        }
        var node = Item(id: id, content: source.content, rotation: 0)
        node.content.richText = node.content.richText.map { RichText("", style: $0.style) }
        node.frame = node.frame.offsetBy(center - node.frame.center)
        (node.meta.layer, node.meta.opacity) = (source.meta.layer, source.meta.opacity)
        return node
    }

    private func newLine(from source: Item, to end: Connector.End, _ model: Board.Habit?, id: UUID) -> Item {
        var start = Connector.End(item: source.id, point: source.bounds.center)
        var end = end
        // Drawn up to the edges at once, for the preview.
        if let target = end.item.flatMap(editor.item) {
            end.point = target.edge(from: target.bounds.center, toward: start.point - target.bounds.center)
        }
        let way = end.point - start.point
        if way != .zero { start.point = source.edge(from: start.point, toward: way) }
        (start.arrow, end.arrow) = (model?.startArrow ?? false, model?.endArrow ?? true)
        var line: Item
        if let part = source.meta.mapPart {
            line = part.look.makeLine(model?.line ?? .solid, from: start, to: end, id: id)
        } else {
            line = Item(id: id, content: .connector(styles.connector(from: start, to: end, color: .black)))
        }
        line.meta.layer = source.meta.layer
        return line
    }

    /// Somewhere near on the side of the handle, with nothing on it.
    private func clearPlace(beside source: Item, _ link: NodeLink) -> Point {
        let box = source.bounds
        let node = newNode(from: source, editor.board.habit(of: source), at: box.center, id: link.node).bounds
        let reach = (max(box.width, box.height) + max(node.width, node.height)) / 2 + 110
        let around = editor.board.visibleItems.filter { !$0.isConnector && !$0.isContainer }.map(\.bounds)
        for distance in [reach, 1.5 * reach, 2 * reach] {
            for turn in [0, 0.6, -0.6, 1.2, -1.2, 1.8, -1.8, 2.4, -2.4, .pi] {
                let angle = link.isLeft ? .pi - turn : turn
                let place = snapped(
                    Point(x: box.midX + distance * cos(angle), y: box.midY + distance * sin(angle)))
                if !around.contains(where: { $0.isWithin(TidyLayout.gap, of: node.centred(at: place)) }) {
                    return place
                }
            }
        }
        let start = node.centred(at: Point(x: box.midX + reach, y: box.midY))
        return editor.clearCorner(for: start, besides: nil) + Point(x: node.width / 2, y: node.height / 2)
    }
}

/// A node that was just made and is being named, and the line it hangs on.
struct NodeNaming {
    let node: UUID
    let line: UUID
}

public extension CanvasController {
    /// Whether Return ends the typing, as in the name of a node.
    var isNaming: Bool { editingItem.flatMap(editor.item)?.meta.mapPart != nil }

    /// Return or Tab in the name of a node. A node that was just drawn out of another goes on to the words of its line.
    /// `false` when the key is a letter like any other.
    func finishName() -> Bool {
        guard isNaming, let id = editingItem else { return false }
        let next = naming
        editingItem = nil
        if let next, next.node == id, editor.item(next.line) != nil {
            (editingItem, afterLabel) = (next.line, id)
        }
        return true
    }

    /// Whether Return ends the typing in the words of a line: on a map, and of a line just drawn with a plus. In those
    /// of any other line it does what it always did.
    var isLabelling: Bool {
        guard let item = editingItem.flatMap(editor.item), item.isConnector else { return false }
        return item.meta.mapPart != nil || afterLabel != nil
    }

    /// Return in the words of a line, after which its new node is selected, to go on from there.
    func finishLabel() {
        let next = afterLabel
        editingItem = nil
        if let next, editor.item(next) != nil { editor.selection = [next] }
    }
}

extension Board {
    /// What things of one kind usually lead to in a map.
    struct Habit {
        let target: NodeKind
        let line: LineKind
        let startArrow: Bool
        let endArrow: Bool
    }

    /// What was last drawn from this node, or else from one of the same kind and theme.
    func habit(of source: Item) -> Habit? {
        guard let part = source.meta.mapPart else { return nil }
        var kinds: [UUID: MapPart] = [:]
        for item in items where !item.isConnector { kinds[item.id] = item.meta.mapPart }
        var found: Habit?
        for item in items.reversed() {
            guard let ends = item.ends, kinds[ends.from] == part, let target = kinds[ends.to],
                case .connector(let line) = item.content
            else { continue }
            let habit = Habit(
                target: target.node, line: item.lineKind, startArrow: line.start.arrow, endArrow: line.end.arrow)
            if ends.from == source.id { return habit }
            found = found ?? habit
        }
        return found
    }

    /// Bends the lines between two things so that none lies on another.
    mutating func spreadLines(between a: UUID, _ b: UUID) {
        let places = items.indices.filter { i in
            items[i].ends.map { Set([$0.from, $0.to]) == [a, b] } == true
        }
        guard places.count > 1 else { return }
        var map = KnowledgeMap(nodes: items.filter { $0.id == a || $0.id == b }, lines: places.map { items[$0] })
        map.route()
        for (i, line) in zip(places, map.lines) { items[i] = line }
    }
}
