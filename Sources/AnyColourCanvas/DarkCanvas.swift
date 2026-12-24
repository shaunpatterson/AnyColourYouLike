import AnyColourCore

/// How a white board looks while the system is in Dark Mode. Only drawing changes: stored colours
/// stay as written, and exports are light, but for a web page of a board that is set to be dark.
extension BoardRenderer {
    public static let darkBackground = RGBA(r: 0.11, g: 0.11, b: 0.12)

    /// Swaps near-black and near-white; other colours read well on either canvas.
    public static func adapted(_ color: RGBA) -> RGBA {
        let channels = [color.r, color.g, color.b]
        if channels.allSatisfy({ $0 < 0.2 }) { return RGBA(r: 1, g: 1, b: 1, a: color.a) }
        if channels.allSatisfy({ $0 > 0.9 }) { return RGBA(r: 0.11, g: 0.11, b: 0.12, a: color.a) }
        return color
    }

    /// Adjusts what sits directly on the canvas. Text on a sticky note or filled shape keeps its
    /// colour, because what is under it does not change.
    static func adapted(_ item: Item) -> Item {
        var item = item
        switch item.content {
        case .ink(var strokes):
            for i in strokes.indices { strokes[i].color = adapted(strokes[i].color) }
            item.content = .ink(strokes)
        case .connector(var line):
            line.color = adapted(line.color)
            item.content = .connector(line)
        case .text: item.content.adaptText()
        case .shape(var shape) where shape.fill == nil || shape.isGraphOnPaper:
            (shape.fill, shape.stroke) = (shape.fill.map(adapted), shape.stroke.map(adapted))
            if let graph = shape.graph { shape.graph?.colors = graph.colors.map { $0.map(adapted) } }
            item.content = .shape(shape)
            item.content.adaptText()
        case .shape, .sticky, .picture, .table, .link, .file, .board: break
        }
        return item
    }
}

public extension Board {
    /// For what keeps the look of a board: one that is set to be dark, in the colors it is drawn with.
    var asItLooks: Self {
        guard isDark(inDarkMode: false) else { return self }
        var next = self
        (next.items, next.background) = (items.map(BoardRenderer.adapted), BoardRenderer.darkBackground)
        return next
    }
}

private extension Shape {
    /// Whether it is a graph on a white or black card, which changes together with all that is on it.
    var isGraphOnPaper: Bool { plot != nil && fill.map { BoardRenderer.adapted($0) != $0 } == true }
}

private extension Item.Content {
    mutating func adaptText() {
        guard var rich = richText else { return }
        rich.restyleAll { style in
            // Highlighted text sits on its highlight, which does not change.
            if style.highlight == nil { style.color = BoardRenderer.adapted(style.color) }
        }
        richText = rich
    }
}
