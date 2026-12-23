import AnyColourCore

/// How a white board looks while the system is in Dark Mode. Only drawing changes: stored colours
/// stay as written, and exports are always light.
extension BoardRenderer {
    static let darkBackground = RGBA(r: 0.11, g: 0.11, b: 0.12)

    /// Swaps near-black and near-white; other colours read well on either canvas.
    static func adapted(_ color: RGBA) -> RGBA {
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
        case .text(var box):
            box.style.color = adapted(box.style.color)
            item.content = .text(box)
        case .shape(var shape) where shape.fill == nil:
            shape.stroke = shape.stroke.map(adapted)
            shape.textStyle.color = adapted(shape.textStyle.color)
            item.content = .shape(shape)
        case .shape, .sticky, .picture, .table, .link, .file, .board: break
        }
        return item
    }
}
