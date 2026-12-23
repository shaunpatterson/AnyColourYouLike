import Foundation

/// Collects closed contours drawn on a 100 x 100 grid and turns them into a unit-square path.
/// Solid contours are wound one way and holes the other, so the non-zero fill rule leaves holes open
/// however the points were listed.
struct ShapeOutline {
    private struct Contour {
        var start: Point
        /// Each segment is its control points (none, one or two) followed by its end.
        var segments: [[Point]] = []
        let hole: Bool

        private var points: [Point] { [start] + segments.flatMap(\.self) }

        /// Twice the signed area of the control polygon; positive when clockwise on screen.
        private var area: Double {
            let ring = points
            return zip(ring, ring.dropFirst() + [start]).reduce(0) { $0 + $1.0.x * $1.1.y - $1.1.x * $1.0.y }
        }

        private var reversed: Self {
            let ends = [start] + segments.compactMap(\.last)
            var result = Self(start: ends[ends.count - 1], hole: hole)
            result.segments = segments.indices.reversed().map { segments[$0].dropLast().reversed() + [ends[$0]] }
            return result
        }

        var elements: [PathElement] {
            let wound = (area < 0) == hole ? self : reversed
            func unit(_ value: Double) -> Double { (value * 1_000).rounded() / 100_000 }
            let body: [PathElement] = wound.segments.map { s in
                switch s.count {
                case 1: .line(x: unit(s[0].x), y: unit(s[0].y))
                case 2: .quad(cx: unit(s[0].x), cy: unit(s[0].y), x: unit(s[1].x), y: unit(s[1].y))
                default:
                    .cubic(
                        c1x: unit(s[0].x), c1y: unit(s[0].y), c2x: unit(s[1].x), c2y: unit(s[1].y),
                        x: unit(s[2].x), y: unit(s[2].y))
                }
            }
            return [.move(x: unit(wound.start.x), y: unit(wound.start.y))] + body + [.close]
        }

        func mapped(_ transform: (Point) -> Point) -> Self {
            var result = self
            result.start = transform(start)
            result.segments = segments.map { $0.map(transform) }
            return result
        }

        var bounds: (low: Point, high: Point) {
            points.reduce((start, start)) { box, p in
                (Point(x: min(box.0.x, p.x), y: min(box.0.y, p.y)), Point(x: max(box.1.x, p.x), y: max(box.1.y, p.y)))
            }
        }
    }

    private var contours: [Contour] = []
    private var isOpen = false

    init() {}

    var path: [PathElement] { contours.flatMap(\.elements) }

    /// Stretched so the outline touches all four sides of the grid.
    var fitted: Self {
        let boxes = contours.map(\.bounds)
        guard let minX = boxes.map(\.low.x).min(), let minY = boxes.map(\.low.y).min(),
            let maxX = boxes.map(\.high.x).max(), let maxY = boxes.map(\.high.y).max(), maxX > minX, maxY > minY
        else { return self }
        var result = self
        result.contours = contours.map { contour in
            contour.mapped { p in
                Point(x: (p.x - minX) / (maxX - minX) * 100, y: (p.y - minY) / (maxY - minY) * 100)
            }
        }
        return result
    }

    /// The point `radius` away from `center` at an angle in degrees, clockwise from the right.
    static func polar(_ center: Point, _ radius: Double, _ degrees: Double) -> Point {
        let angle = degrees * .pi / 180
        return Point(x: center.x + radius * cos(angle), y: center.y + radius * sin(angle))
    }

    mutating func move(to point: Point, hole: Bool) {
        contours.append(Contour(start: point, hole: hole))
        isOpen = true
    }

    /// Adds a segment given as its control points followed by its end.
    mutating func add(_ segment: [Point]) {
        guard let end = segment.last else { return }
        if isOpen {
            contours[contours.count - 1].segments.append(segment)
        } else {
            move(to: end, hole: false)
        }
    }

    /// A straight line to `point`, skipped when already there.
    mutating func line(to point: Point) {
        if isOpen, let last = contours.last, (last.segments.last?.last ?? last.start).distance(to: point) < 0.01 {
            return
        }
        add([point])
    }

    mutating func polygon(_ points: [Point], hole: Bool) {
        guard let first = points.first else { return }
        move(to: first, hole: hole)
        for point in points.dropFirst() { line(to: point) }
        isOpen = false
    }

    /// Continues with an elliptical arc; angles are degrees clockwise from the right.
    mutating func arc(_ center: Point, _ radius: Point, from start: Double, sweep: Double) {
        func point(_ degrees: Double) -> Point {
            let angle = degrees * .pi / 180
            return Point(x: center.x + radius.x * cos(angle), y: center.y + radius.y * sin(angle))
        }
        func tangent(_ degrees: Double, _ length: Double) -> Point {
            let angle = degrees * .pi / 180
            return Point(x: -radius.x * sin(angle) * length, y: radius.y * cos(angle) * length)
        }
        line(to: point(start))
        let end = start + sweep
        var angle = start
        while abs(end - angle) > 1e-6 {
            // Splitting at quarter turns keeps every control point inside the ellipse's box.
            let next =
                sweep > 0
                ? min(end, ((angle / 90 + 1e-9).rounded(.down) + 1) * 90)
                : max(end, ((angle / 90 - 1e-9).rounded(.up) - 1) * 90)
            let length = 4.0 / 3 * tan((next - angle) * .pi / 720)
            add([point(angle) + tangent(angle, length), point(next) - tangent(next, length), point(next)])
            angle = next
        }
    }

    mutating func ellipse(_ center: Point, _ radius: Point, hole: Bool) {
        move(to: Point(x: center.x + radius.x, y: center.y), hole: hole)
        arc(center, radius, from: 0, sweep: 360)
        isOpen = false
    }

    mutating func roundedRect(_ rect: Rect, radius: Double, hole: Bool) {
        let (left, top) = (rect.x + radius, rect.y + radius)
        let (right, bottom) = (rect.x + rect.width - radius, rect.y + rect.height - radius)
        let corner = Point(x: radius, y: radius)
        move(to: Point(x: left, y: rect.y), hole: hole)
        arc(Point(x: right, y: top), corner, from: 270, sweep: 90)
        arc(Point(x: right, y: bottom), corner, from: 0, sweep: 90)
        arc(Point(x: left, y: bottom), corner, from: 90, sweep: 90)
        arc(Point(x: left, y: top), corner, from: 180, sweep: 90)
        isOpen = false
    }
}

extension ShapeOutline {
    /// Draws from space-separated commands on the 100 x 100 grid. Every contour closes itself.
    /// - `M x y` starts a solid contour, `H x y` a hole; further pairs are lines, as after `L`.
    /// - `Q cx cy x y` and `C c1x c1y c2x c2y x y` are Béziers.
    /// - `A cx cy r start sweep` and `B cx cy rx ry start sweep` are circular and elliptical arcs.
    /// - `E cx cy rx ry` is a solid ellipse, `O` a hole.
    /// - `R x y width height radius` is a solid rounded rectangle, `W` a hole.
    /// - `Z` ends the contour, so that a following arc starts a new one.
    init(script: String) {
        self.init()
        var command = ""
        var values: [Double] = []
        for token in script.split(whereSeparator: \.isWhitespace) {
            guard let value = Double(token) else {
                (command, values) = (String(token), [])
                if command == "Z" { isOpen = false }
                continue
            }
            values.append(value)
            guard values.count == Self.arity(command) else { continue }
            switch command {
            case "M", "H", "L", "Q", "C": segment(command, values)
            default: figure(command, values)
            }
            if command == "M" || command == "H" { command = "L" }
            values = []
        }
    }

    private static func arity(_ command: String) -> Int {
        switch command {
        case "M", "H", "L": 2
        case "Q", "E", "O": 4
        case "A", "R", "W": 5
        case "C", "B": 6
        default: 0
        }
    }

    private mutating func segment(_ command: String, _ v: [Double]) {
        let points = stride(from: 0, to: v.count, by: 2).map { Point(x: v[$0], y: v[$0 + 1]) }
        switch command {
        case "M": move(to: points[0], hole: false)
        case "H": move(to: points[0], hole: true)
        default: add(points)
        }
    }

    private mutating func figure(_ command: String, _ v: [Double]) {
        let center = Point(x: v[0], y: v[1])
        switch command {
        case "A": arc(center, Point(x: v[2], y: v[2]), from: v[3], sweep: v[4])
        case "B": arc(center, Point(x: v[2], y: v[3]), from: v[4], sweep: v[5])
        case "E", "O": ellipse(center, Point(x: v[2], y: v[3]), hole: command == "O")
        case "R", "W":
            roundedRect(Rect(x: v[0], y: v[1], width: v[2], height: v[3]), radius: v[4], hole: command == "W")
        default: break
        }
    }

    /// Reflected left to right.
    static func mirrored(_ path: [PathElement]) -> [PathElement] { mapped(path) { (1 - $0, $1) } }
    /// Reflected top to bottom.
    static func flipped(_ path: [PathElement]) -> [PathElement] { mapped(path) { ($0, 1 - $1) } }
    /// Turned a quarter turn clockwise.
    static func turned(_ path: [PathElement]) -> [PathElement] { mapped(path) { (1 - $1, $0) } }

    private static func mapped(
        _ path: [PathElement], _ f: (Double, Double) -> (Double, Double)
    ) -> [PathElement] {
        path.map { element in
            switch element {
            case .move(let x, let y):
                let p = f(x, y)
                return .move(x: p.0, y: p.1)
            case .line(let x, let y):
                let p = f(x, y)
                return .line(x: p.0, y: p.1)
            case .quad(let cx, let cy, let x, let y):
                let (c, p) = (f(cx, cy), f(x, y))
                return .quad(cx: c.0, cy: c.1, x: p.0, y: p.1)
            case .cubic(let c1x, let c1y, let c2x, let c2y, let x, let y):
                let (a, b, p) = (f(c1x, c1y), f(c2x, c2y), f(x, y))
                return .cubic(c1x: a.0, c1y: a.1, c2x: b.0, c2y: b.1, x: p.0, y: p.1)
            case .close: return .close
            }
        }
    }
}
