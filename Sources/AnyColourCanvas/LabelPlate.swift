import AnyColourCore

/// The words on a line, and what they stand on so that the line does not run through them.
struct LabelPlate {
    static let style = TextStyle(size: 13, alignment: .center)
    private static let (height, corner) = (32.0, 4.0)
    /// Around words that take up one line.
    private static let margin = (x: 5.0, y: 6.0)

    /// Where the words go, with room to spare.
    let words: Rect
    let ground: Rect
    let corner = Self.corner

    init(_ label: String, at middle: Point) {
        let width = Double(label.count) * 8 + 24
        let box = Rect(x: middle.x - width / 2, y: middle.y - Self.height / 2, width: width, height: Self.height)
        let needed = WordFit.width(of: label, size: Self.style.size) + 2 * Self.margin.x
        let isOneLine = needed < width && !label.contains(where: \.isNewline)
        words = box
        ground =
            isOneLine
            ? Rect(
                x: middle.x - needed / 2, y: box.y + Self.margin.y, width: needed,
                height: box.height - 2 * Self.margin.y)
            : box
    }

    /// Words that can be read on a canvas of this color.
    static func ink(on canvas: RGBA) -> RGBA {
        0.3 * canvas.r + 0.59 * canvas.g + 0.11 * canvas.b < 0.45 ? .white : .black
    }
}

/// The head of an arrow, which grows with the line.
enum ArrowHead {
    /// Half the angle at the tip.
    static let angle = Double.pi / 7

    /// The thickest line that has a head to match.
    private static let limit = 20.0

    static func length(_ width: Double) -> Double {
        BoardRenderer.arrowLength + width + 2 * max(0, min(width, limit) - 2)
    }

    /// The line without what its heads cover, where it would show on both sides of the tip.
    static func shaft(of line: Connector, _ points: [Point]) -> [Point] {
        guard line.lineWidth > 3, points.count > 1 else { return points }
        let inset = length(line.lineWidth) * 0.8
        var kept = points
        if line.end.arrow { kept = shortened(kept, by: inset) }
        if line.start.arrow { kept = Array(shortened(kept.reversed(), by: inset).reversed()) }
        return kept
    }

    private static func shortened(_ points: [Point], by inset: Double) -> [Point] {
        var (kept, left) = (points, inset)
        while kept.count > 1 {
            let (end, before) = (kept[kept.count - 1], kept[kept.count - 2])
            let length = end.distance(to: before)
            if length > left {
                let share = left / length
                kept[kept.count - 1] = Point(
                    x: end.x + (before.x - end.x) * share, y: end.y + (before.y - end.y) * share)
                return kept
            }
            left -= length
            kept.removeLast()
        }
        return points
    }
}
