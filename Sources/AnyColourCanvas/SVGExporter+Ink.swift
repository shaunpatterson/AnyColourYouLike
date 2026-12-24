import AnyColourCore
import Foundation

extension SVGWriter {
    mutating func draw(_ strokes: [Stroke]) {
        for stroke in strokes { draw(stroke) }
    }

    private mutating func draw(_ stroke: Stroke) {
        let points = stroke.boardPoints
        guard !points.isEmpty else { return }
        var clip = ""
        let t = stroke.transform
        // A partly erased stroke: the mask is in the stroke's own coordinates.
        if let mask = stroke.mask {
            let matrix = [t.a, t.b, t.c, t.d, t.tx, t.ty].map { String($0) }.joined(separator: " ")
            let rule = mask.evenOdd ? "evenodd" : "nonzero"
            clip = self.clip(
                "<path d=\"\(Self.data(mask.elements))\" transform=\"matrix(\(matrix))\" clip-rule=\"\(rule)\"/>")
        }
        let count = Double(points.count)
        let scale = abs(t.a * t.d - t.b * t.c).squareRoot()
        let look = InkLook(stroke.inkType)
        let widths = stroke.points.map { max(InkLook.thinnest, $0.width * look.share - look.less) * scale }
        var color = stroke.color
        color.a *= look.strength * min(1, stroke.points.reduce(0) { $0 + $1.opacity } / count)
        if InkRibbon.isNeeded(for: widths) {
            let outline = InkRibbon(points, widths: widths).outline
            body += "<path d=\"\(outline)\"\(Self.paint("fill", color))\(clip)/>"
            return
        }
        // A single point is a dot, which needs a segment for its round cap to show.
        let path = Self.start(points[0]) + (points.count == 1 ? "l0 0" : Self.curve(along: points))
        body += "<path d=\"\(path)\" fill=\"none\"\(Self.paint("stroke", color))"
        body += " stroke-width=\"\(Self.number(widths.reduce(0, +) / count))\""
        body += " stroke-linecap=\"round\" stroke-linejoin=\"round\"\(clip)/>"
    }
}

private extension SVGWriter {
    static func pair(_ point: Point) -> String { number(point.x) + " " + number(point.y) }

    static func start(_ point: Point) -> String { "M" + pair(point) }

    /// From the first point to the last, rounded off between them much as PencilKit does.
    static func curve(along points: [Point]) -> String {
        var path = ""
        for (point, next) in zip(points.dropFirst(), points.dropFirst(2)) {
            path += "Q" + pair(point) + " " + pair(Point(x: (point.x + next.x) / 2, y: (point.y + next.y) / 2))
        }
        return path + "L" + pair(points[points.count - 1])
    }
}

/// How PencilKit draws an ink, as measured: a point 10 wide makes a line 16 wide with a pen and 17 with a pencil. The
/// grain of an ink becomes an even tint.
private struct InkLook {
    static let thinnest = 0.2

    /// What a line gains in width for each step of the point.
    var share = 2.0
    var less = 0.0
    var strength = 1.0

    init(_ inkType: String) {
        switch inkType.split(separator: ".").last {
        case "marker": (share, strength) = (1, 0.8)
        case "pencil", "watercolor": share = 1.75
        case "crayon": (share, strength) = (1.9, 0.75)
        default: less = 4
        }
    }
}

/// A line that is thicker where the pen was pressed harder, which SVG can only draw as an outline.
private struct InkRibbon {
    /// Lines that vary less than this look the same drawn as lines.
    private static let least = 1.1
    /// The cosine of the sharpest turn that the two edges can take by themselves.
    private static let sharpest = 0.7

    /// One edge out, round the end, and back along the other.
    private(set) var outline = ""

    static func isNeeded(for widths: [Double]) -> Bool {
        guard widths.count > 1, let thin = widths.min(), let thick = widths.max() else { return false }
        return thick > thin * Self.least
    }

    init(_ points: [Point], widths: [Double]) {
        // Twice the same point has no direction.
        var line: [(at: Point, half: Double)] = []
        for (point, width) in zip(points, widths) {
            if line.last?.at == point {
                line[line.count - 1].half = max(line[line.count - 1].half, width / 2)
            } else {
                line.append((point, width / 2))
            }
        }
        guard line.count > 1 else {
            if let dot = line.first { outline = Self.circle(at: dot.at, dot.half) }
            return
        }
        let steps = zip(line, line.dropFirst()).map { Self.direction(from: $0.at, to: $1.at) }
        var (out, back): ([Point], [Point]) = ([], [])
        var corners = ""
        for (i, spot) in line.enumerated() {
            let (before, after) = (steps[max(0, i - 1)], steps[min(i, steps.count - 1)])
            var along = Self.direction(from: Point(x: -before.x, y: -before.y), to: after)
            if along == .zero { along = before }
            if before.x * after.x + before.y * after.y < Self.sharpest {
                corners += Self.circle(at: spot.at, spot.half)
            }
            let side = Point(x: along.y * spot.half, y: -along.x * spot.half)
            out.append(Point(x: spot.at.x + side.x, y: spot.at.y + side.y))
            back.append(Point(x: spot.at.x - side.x, y: spot.at.y - side.y))
        }
        back.reverse()
        let ends = [line[line.count - 1].half, line[0].half]
        outline =
            SVGWriter.start(out[0]) + SVGWriter.curve(along: out) + Self.cap(ends[0], to: back[0])
            + SVGWriter.curve(along: back) + Self.cap(ends[1], to: out[0]) + "Z" + corners
    }

    /// A unit long, or nothing between two points in the same place.
    private static func direction(from a: Point, to b: Point) -> Point {
        let (x, y) = (b.x - a.x, b.y - a.y)
        let length = (x * x + y * y).squareRoot()
        return length > 0 ? Point(x: x / length, y: y / length) : .zero
    }

    private static func cap(_ radius: Double, to end: Point) -> String { arc(radius, "0 0 1 " + SVGWriter.pair(end)) }

    /// Goes round the same way as the outline, or it would cut a hole.
    private static func circle(at center: Point, _ radius: Double) -> String {
        let across = SVGWriter.number(radius * 2)
        return SVGWriter.start(Point(x: center.x - radius, y: center.y))
            + arc(radius, "0 0 1 \(across) 0").lowercased()
            + arc(radius, "0 0 1 -\(across) 0").lowercased() + "z"
    }

    private static func arc(_ radius: Double, _ rest: String) -> String {
        "A" + SVGWriter.number(radius) + " " + SVGWriter.number(radius) + " " + rest
    }
}
