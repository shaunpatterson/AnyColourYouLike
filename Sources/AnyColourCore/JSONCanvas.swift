import Foundation

/// The open [JSON Canvas 1.0](https://jsoncanvas.org/spec/1.0/) format.
///
/// A group becomes a dashed frame with its label in the top corner, grouped with the nodes inside it.
public enum JSONCanvas {
    private static let labelHeight = 32.0
    private static let groupMargin = 20.0
    private static let presets: [(String, RGBA)] = [
        ("1", .red), ("2", .orange), ("3", .yellow), ("4", .green), ("5", RGBA(r: 0.2, g: 0.75, b: 0.85)),
        ("6", .purple),
    ]

    private struct Node: Codable {
        var id, type: String
        var x, y, width, height: Double
        var color, text, file, url, label: String?

        init(id: String, type: String, frame: Rect) {
            (self.id, self.type) = (id, type)
            (x, y, width, height) = (
                frame.x.rounded(), frame.y.rounded(), frame.width.rounded(), frame.height.rounded()
            )
        }

        var frame: Rect? {
            guard ImportLimit.allows(x, y, width, height), width > 0, height > 0 else { return nil }
            return Rect(x: x, y: y, width: width, height: height)
        }
    }

    private struct Edge: Codable {
        var id, fromNode, toNode: String
        var fromSide, toSide, fromEnd, toEnd, color, label: String?
    }

    private struct Document: Encodable {
        var nodes: [Node]
        var edges: [Edge]
    }

    private struct Incoming: Decodable {
        var nodes: [Lossy<Node>]?
        var edges: [Lossy<Edge>]?
    }

    /// The node an item was written as, and where that node is.
    private typealias Written = [UUID: (node: String, frame: Rect)]

    // MARK: Export

    /// The visible items as a canvas. Ink, and lines with a loose end, have no equivalent and are left out.
    public static func export(_ board: Board) throws -> Data {
        let items = board.visibleItems
        var written: Written = [:]
        var nodes = groupNodes(items, written: &written)
        for item in items where written[item.id] == nil {
            guard let node = node(for: item) else { continue }
            written[item.id] = (node.id, item.bounds)
            nodes.append(node)
        }
        let edges = items.compactMap { edge(for: $0, written: written) }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        return try encoder.encode(Document(nodes: nodes, edges: edges))
    }

    private static func isGroupFrame(_ item: Item) -> Bool {
        guard case .shape(let shape) = item.content else { return false }
        return shape.kind == .roundedRectangle && shape.fill == nil && shape.dash == .dashed && shape.text.isEmpty
    }

    private static func label(of frame: Rect, among members: [Item]) -> (id: UUID, text: String)? {
        for member in members {
            guard case .text(let box) = member.content, abs(box.frame.x - frame.x) < 1,
                abs(box.frame.y - frame.y) < 1, abs(box.frame.width - frame.width) < 1
            else { continue }
            return (member.id, box.text)
        }
        return nil
    }

    /// Group nodes, outermost first so that they sit underneath.
    private static func groupNodes(_ items: [Item], written: inout Written) -> [Node] {
        let grouped = Dictionary(grouping: items.filter { $0.group != nil }) { $0.group }
        var seen: Set<UUID> = []
        var nodes = items.filter(\.isContainer).map { item in
            var node = Node(id: item.id.uuidString, type: "group", frame: item.frame)
            node.label = FrameTitle.text(of: item)
            written[item.id] = (node.id, item.frame)
            return node
        }
        for group in items.compactMap(\.group) where seen.insert(group).inserted {
            let members = grouped[group] ?? []
            let frames = members.filter(isGroupFrame)
            for frame in frames {
                var node = Node(id: frame.id.uuidString, type: "group", frame: frame.bounds)
                written[frame.id] = (node.id, frame.bounds)
                if let label = label(of: frame.frame, among: members) {
                    node.label = label.text
                    written[label.id] = (node.id, frame.bounds)
                }
                nodes.append(node)
            }
            let boxes = members.filter { node(for: $0) != nil }
            guard frames.isEmpty, boxes.count > 1 else { continue }
            let around = boxes.dropFirst().reduce(boxes[0].bounds) { $0.union($1.bounds) }.insetBy(-groupMargin)
            nodes.append(Node(id: group.uuidString, type: "group", frame: around))
        }
        return nodes.sorted { $0.width * $0.height > $1.width * $1.height }
    }

    private static func node(for item: Item) -> Node? {
        var node = Node(id: item.id.uuidString, type: "text", frame: item.bounds)
        switch item.content {
        case .sticky(let sticky): (node.text, node.color) = (sticky.text, canvasColor(sticky.color))
        case .text(let box): node.text = box.text
        case .shape(let shape):
            (node.text, node.color) = (shape.text, (shape.fill ?? shape.stroke).map(canvasColor))
        case .table(let table): node.text = markdown(table)
        case .board(let card): node.text = card.title
        case .link(let link): (node.type, node.url) = ("link", link.url)
        case .file(let file): (node.type, node.file) = ("file", file.name)
        case .picture(let picture): (node.type, node.file) = ("file", picture.asset)
        case .ink, .connector: return nil
        }
        return node
    }

    private static func markdown(_ table: Table) -> String {
        let (count, overflow) = table.rows.multipliedReportingOverflow(by: table.columns)
        guard !overflow, table.rows > 0, table.columns > 0, count == table.cells.count else { return "" }
        var lines = (0..<table.rows).map { row in
            let cells = (0..<table.columns).map { column in
                table[row, column].replacing("|", with: "\\|").replacing("\n", with: " ")
            }
            return "| \(cells.joined(separator: " | ")) |"
        }
        lines.insert("|" + String(repeating: " --- |", count: table.columns), at: 1)
        return lines.joined(separator: "\n")
    }

    private static func edge(for item: Item, written: Written) -> Edge? {
        guard case .connector(let line) = item.content, let from = line.start.item.flatMap({ written[$0] }),
            let to = line.end.item.flatMap({ written[$0] })
        else { return nil }
        return Edge(
            id: item.id.uuidString, fromNode: from.node, toNode: to.node,
            fromSide: side(of: line.start.point, on: from.frame), toSide: side(of: line.end.point, on: to.frame),
            fromEnd: line.start.arrow ? "arrow" : "none", toEnd: line.end.arrow ? "arrow" : "none",
            color: line.color == .black ? nil : canvasColor(line.color), label: line.label)
    }

    /// The side of `frame` that `point` is closest to facing.
    private static func side(of point: Point, on frame: Rect) -> String {
        let d = point - frame.center
        if abs(d.x) * frame.height > abs(d.y) * frame.width { return d.x < 0 ? "left" : "right" }
        return d.y < 0 ? "top" : "bottom"
    }

    private static func canvasColor(_ color: RGBA) -> String {
        presets.first { $0.1 == color }?.0 ?? color.cssHex
    }

    // MARK: Import

    /// The canvas as new items, back to front, with connectors last. Malformed nodes and edges are skipped.
    public static func items(from data: Data) throws -> [Item] {
        try ImportLimit.check(data, limit: ImportLimit.bytes)
        let canvas = try JSONDecoder().decode(Incoming.self, from: data)
        let nodes = canvas.nodes ?? []
        let edges = canvas.edges ?? []
        guard nodes.count + edges.count <= ImportLimit.entries else { throw InterchangeError.tooLarge }
        var items: [Item] = []
        var targets: [String: (item: UUID, frame: Rect)] = [:]
        var frames: [(item: UUID, frame: Rect)] = []
        for node in nodes.compactMap(\.value) {
            guard targets[node.id] == nil, let frame = node.frame, let content = content(of: node, in: frame) else {
                continue
            }
            let item = Item(content: content)
            targets[node.id] = (item.id, frame)
            items.append(item)
            guard node.type == "group" else { continue }
            frames.append((item.id, frame))
            if let text = node.label, !text.isEmpty {
                let top = Rect(x: frame.x, y: frame.y, width: frame.width, height: labelHeight)
                let box = Item(content: .text(TextBox(frame: top, text: ImportLimit.text(text))))
                frames.append((box.id, frame))
                items.append(box)
            }
        }
        group(&items, within: frames)
        items += edges.compactMap { $0.value.flatMap { connector(for: $0, targets: targets) } }
        return items
    }

    private static func content(of node: Node, in frame: Rect) -> Item.Content? {
        switch node.type {
        case "text":
            guard let text = node.text.map(ImportLimit.text) else { return nil }
            guard let color = node.color else { return .text(TextBox(frame: frame, text: text)) }
            return .sticky(Sticky(frame: frame, text: text, color: rgba(color) ?? .yellow))
        case "link":
            guard let url = node.url else { return nil }
            guard let safe = ImportLimit.webLink(url) else {
                return .text(TextBox(frame: frame, text: ImportLimit.text(url)))
            }
            return .link(LinkCard(frame: frame, url: safe, title: URL(string: safe)?.host() ?? safe))
        case "file":
            // The file itself is not part of a canvas, so its path is all there is to show.
            return node.file.map { path in
                .shape(
                    Shape(
                        kind: .rectangle, frame: frame, fill: nil, stroke: .gray, text: ImportLimit.text(path)))
            }
        case "group":
            var shape = Shape(
                kind: .roundedRectangle, frame: frame, fill: nil, stroke: node.color.flatMap(rgba) ?? .gray)
            shape.dash = .dashed
            return .shape(shape)
        default: return nil
        }
    }

    /// Puts everything inside a group frame in that frame's group. Nested frames join the outermost.
    private static func group(_ items: inout [Item], within frames: [(item: UUID, frame: Rect)]) {
        guard !frames.isEmpty else { return }
        let outermost = frames.map(\.frame).sorted { $0.width * $0.height > $1.width * $1.height }
        let ids = outermost.map { _ in UUID() }
        for i in items.indices {
            let box = items[i].frame
            let corner = Point(x: box.maxX, y: box.maxY)
            items[i].group =
                outermost.firstIndex { $0.contains(Point(x: box.x, y: box.y)) && $0.contains(corner) }.map { ids[$0] }
        }
    }

    private static func connector(for edge: Edge, targets: [String: (item: UUID, frame: Rect)]) -> Item? {
        guard let from = targets[edge.fromNode], let to = targets[edge.toNode] else { return nil }
        let start = anchor(edge.fromSide, on: from.frame, toward: to.frame.center)
        let end = anchor(edge.toSide, on: to.frame, toward: from.frame.center)
        var line = Connector(
            start: .init(item: from.item, point: start, arrow: edge.fromEnd == "arrow"),
            end: .init(item: to.item, point: end, arrow: edge.toEnd != "none"),
            color: edge.color.flatMap(rgba) ?? .black)
        line.label = edge.label.map(ImportLimit.text)
        return Item(content: .connector(line))
    }

    private static func anchor(_ name: String?, on frame: Rect, toward other: Point) -> Point {
        switch name ?? side(of: other, on: frame) {
        case "top": Point(x: frame.midX, y: frame.minY)
        case "bottom": Point(x: frame.midX, y: frame.maxY)
        case "left": Point(x: frame.minX, y: frame.midY)
        case "right": Point(x: frame.maxX, y: frame.midY)
        default: anchor(nil, on: frame, toward: other)
        }
    }

    private static func rgba(_ canvasColor: String) -> RGBA? {
        presets.first { $0.0 == canvasColor }?.1 ?? RGBA(cssHex: canvasColor)
    }
}
