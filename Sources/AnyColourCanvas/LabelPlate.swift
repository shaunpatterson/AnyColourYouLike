import AnyColourCore

/// The words on a line, and what they stand on so that the line does not run through them.
struct LabelPlate {
    private static let height = 32.0
    /// Around words that take up one line.
    private static let margin = (x: 5.0, y: 6.0)

    let label: String
    var style = TextStyle(size: 13, alignment: .center)
    /// Where the words go, with room to spare.
    let words: Rect
    let ground: Rect
    let corner: Double
    let color: RGBA

    /// `onMap` is the color of the canvas for the line of a knowledge map, where there is only as much of that behind
    /// the words as they need. Any other line has the white plate it always had, so that boards look as they did.
    init(_ label: String, at middle: Point, onMap canvas: RGBA?) {
        let width = Double(label.count) * 8 + 24
        let box = Rect(x: middle.x - width / 2, y: middle.y - Self.height / 2, width: width, height: Self.height)
        (self.label, words) = (label, box)
        guard let canvas else {
            (ground, corner, color) = (box, 8, .white)
            return
        }
        (corner, color, style.color) = (4, canvas, BoardRenderer.ink(on: canvas))
        let needed = WordFit.width(of: label, size: style.size) + 2 * Self.margin.x
        guard needed < width, !label.contains(where: \.isNewline) else {
            ground = box
            return
        }
        ground = Rect(
            x: middle.x - needed / 2, y: box.y + Self.margin.y, width: needed, height: box.height - 2 * Self.margin.y)
    }
}

/// The head of an arrow. On a knowledge map it grows with the line.
enum ArrowHead {
    /// Half the angle at the tip.
    static let angle = Double.pi / 7

    /// The thickest line that has a head to match.
    private static let limit = 20.0

    static func length(_ width: Double, isOnMap: Bool) -> Double {
        BoardRenderer.arrowLength + width + (isOnMap ? 2 * max(0, min(width, limit) - 2) : 0)
    }

    /// The line of a map without what its heads cover, where it would show on both sides of the tip.
    static func shaft(of line: Connector, _ points: [Point]) -> [Point] {
        guard line.lineWidth > 3, line.tip == nil || line.tip == .filled, points.count > 1 else { return points }
        let inset = length(line.lineWidth, isOnMap: true) * 0.8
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
