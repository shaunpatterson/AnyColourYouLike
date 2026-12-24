import Foundation

public extension MermaidFlowchart {
    /// The shapes, notes and frames among `items`, and the lines that join them. `nil` when no line joins any.
    /// `writing` is what is written on notes by hand.
    init?(describing items: [Item], writing: [UUID: String] = [:]) {
        self.init()
        let frames = items.filter(\.isContainer)
        let joined = Set(items.flatMap(Self.ends))
        var names: [UUID: String] = [:]
        for (i, frame) in frames.enumerated() {
            names[frame.id] = "g\(i + 1)"
            groups.append(Group(id: "g\(i + 1)", title: FrameTitle.text(of: frame)))
        }
        let places = Dictionary(frames.enumerated().map { ($1.id, $0) }) { first, _ in first }
        for (i, frame) in frames.enumerated() {
            groups[i].parent = frame.meta.container.flatMap { places[$0] }
        }
        // From the top down, as somebody would write it.
        let order = TidyLayout.readingRows(items.map(\.bounds)).joined().map { items[$0] }
        for item in order where !item.isContainer && item.takesLines {
            let words = [item.text, writing[item.id] ?? ""].filter { !$0.isEmpty }.joined(separator: "\n")
            guard joined.contains(item.id) || !words.isEmpty else { continue }
            let id = "n\(nodes.count + 1)"
            names[item.id] = id
            var node = Node(id: id, text: words, shape: MermaidShape.kind(of: item))
            node.group = item.meta.container.flatMap { places[$0] }
            if case .sticky(let note) = item.content { node.fill = note.color }
            if case .shape(let shape) = item.content, shape.fill != MermaidShape.fill { node.fill = shape.fill }
            nodes.append(node)
        }
        var (down, across) = (0.0, 0.0)
        for item in items {
            guard case .connector(let line) = item.content, let start = line.start.item, let end = line.end.item,
                let from = names[start], let to = names[end]
            else { continue }
            var edge = Edge(from: from, to: to, text: line.label ?? "")
            (edge.startArrow, edge.endArrow) = (line.start.arrow, line.end.arrow)
            (edge.isDotted, edge.isThick) = (line.dash != nil && line.dash != .solid, line.lineWidth >= 4)
            // Mermaid only writes arrows from left to right.
            if edge.startArrow, !edge.endArrow {
                (edge.from, edge.to, edge.startArrow, edge.endArrow) = (to, from, false, true)
            }
            edges.append(edge)
            down += abs(line.end.point.y - line.start.point.y)
            across += abs(line.end.point.x - line.start.point.x)
        }
        if edges.isEmpty { return nil }
        direction = across > down ? .right : .down
    }

    private static func ends(of item: Item) -> [UUID] {
        guard case .connector(let line) = item.content else { return [] }
        return [line.start.item, line.end.item].compactMap(\.self)
    }

    /// The chart as text that Mermaid reads.
    var text: String {
        var lines = ["flowchart \(direction.rawValue)"]
        write(nil, indent: "    ", to: &lines)
        lines += edges.map { "    \($0.from) \(Self.sign($0)) \($0.to)" }
        for node in nodes {
            let looks = [("fill", node.fill), ("stroke", node.stroke), ("color", node.color)]
                .compactMap { look in look.1.map { "\(look.0):\($0.cssHex)" } }
            if !looks.isEmpty { lines.append("    style \(node.id) \(looks.joined(separator: ","))") }
        }
        return lines.joined(separator: "\n") + "\n"
    }

    private func write(_ group: Int?, indent: String, to lines: inout [String]) {
        for node in nodes where node.group == group {
            let (open, close) = MermaidScanner.brackets(for: node.shape)
            lines.append("\(indent)\(node.id)\(open)\(Self.quoted(node.text))\(close)")
        }
        for (i, inner) in groups.enumerated() where inner.parent == group {
            lines.append("\(indent)subgraph \(inner.id)[\(Self.quoted(inner.title))]")
            write(i, indent: indent + "    ", to: &lines)
            lines.append("\(indent)end")
        }
    }

    private static func quoted(_ words: String) -> String {
        let safe = words.replacingOccurrences(of: "#", with: "#35;").replacingOccurrences(of: "\"", with: "#quot;")
            .replacingOccurrences(of: "\n", with: "<br/>")
        return "\"\(safe)\""
    }

    private static func sign(_ edge: Edge) -> String {
        let (start, end) = (edge.startArrow ? "<" : "", edge.endArrow ? ">" : "")
        let middle =
            edge.isDotted ? "-.-" : edge.isThick ? (edge.endArrow ? "==" : "===") : edge.endArrow ? "--" : "---"
        let words = edge.text.isEmpty ? "" : "|\(quoted(edge.text))|"
        return "\(start)\(middle)\(end)\(words)"
    }
}
