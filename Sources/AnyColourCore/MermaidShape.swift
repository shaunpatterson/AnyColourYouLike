import Foundation

/// What the nodes of a flowchart look like on a board, and which kind of node a shape on a board is.
enum MermaidShape {
    typealias Kind = MermaidFlowchart.Node.Shape

    static let fill = RGBA(r: 0.91, g: 0.94, b: 1)
    static let stroke = RGBA(r: 0.36, g: 0.45, b: 0.68)
    private static let text = TextStyle(size: 16, alignment: .center)
    /// Wide enough for nearly any letter at that size.
    private static let letter = 8.8
    private static let lineHeight = 20.0
    /// Longer lines are broken.
    private static let widest = 230.0
    private static let margin = (x: 16.0, y: 14.0)

    /// The drawings of the library that stand for the kinds the canvas has no shape of its own for.
    /// Most of those leave room in their frame, which a node has no use for.
    private static let drawings: [(kind: Kind, path: [PathElement])] = [
        (.cylinder, "Database"), (.subroutine, "Predefined Process"), (.stadium, "Terminator"),
    ]
    .compactMap { kind, name in
        let entry = ShapeLibrary.entries.first { $0.name == name && $0.category == "Flowchart" }
        guard let path = entry?.path, path.bounds.width > 0, path.bounds.height > 0 else { return nil }
        let box = path.bounds
        return (kind, path.map { $0.mapped { Point(x: ($0.x - box.x) / box.width, y: ($0.y - box.y) / box.height) } })
    }
    private static let kinds: [(kind: Kind, shape: Shape.Kind)] = [
        (.box, .rectangle), (.rounded, .roundedRectangle), (.circle, .ellipse), (.diamond, .diamond),
        (.hexagon, .hexagon), (.leaning, .parallelogram), (.trapezoid, .trapezoid),
    ]

    static func shape(for node: MermaidFlowchart.Node) -> Shape {
        let frame = size(for: node.text, kind: node.shape)
        var shape = Shape(kind: kinds.first { $0.kind == node.shape }?.shape ?? .rectangle, frame: frame)
        if let path = drawings.first(where: { $0.kind == node.shape })?.path {
            (shape.kind, shape.path) = (.custom, path)
        }
        (shape.fill, shape.stroke, shape.lineWidth) = (node.fill ?? fill, node.stroke ?? stroke, 2)
        (shape.textStyle, shape.text) = (text, node.text)
        if let color = node.color { shape.textStyle.color = color }
        return shape
    }

    /// Room for the words, also in shapes that narrow towards their corners.
    private static func size(for words: String, kind: Kind) -> Rect {
        let lines = words.split(separator: "\n", omittingEmptySubsequences: false).map { Double($0.count) * letter }
        let width = min(widest, max(64, lines.max() ?? 0))
        let height = lines.reduce(0) { $0 + max(1, ($1 / width).rounded(.up)) * lineHeight }
        let (wide, high): (Double, Double) =
            switch kind {
            case .diamond: (1.7, 2.2)
            case .circle: (1.35, 1.7)
            case .hexagon, .leaning, .trapezoid: (1.4, 1.2)
            case .cylinder: (1.1, 1.8)
            case .stadium, .subroutine: (1.25, 1.1)
            case .box, .rounded, .flag: (1, 1)
            }
        return Rect(
            x: 0, y: 0, width: (width * wide + 2 * margin.x).rounded(), height: (height * high + 2 * margin.y).rounded()
        )
    }

    static func kind(of item: Item) -> Kind {
        guard case .shape(let shape) = item.content else { return .rounded }
        if let found = kinds.first(where: { $0.shape == shape.kind }) { return found.kind }
        return drawings.first { $0.path == shape.path }?.kind ?? .box
    }
}
