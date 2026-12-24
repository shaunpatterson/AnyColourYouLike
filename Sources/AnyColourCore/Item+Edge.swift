import Foundation

extension Item {
    /// Where a line that begins at `start`, inside the item, and goes the way of `d` leaves what is drawn of it.
    func edge(from start: Point, toward d: Point) -> Point {
        // As if the item were upright, and the line turned instead.
        let center = frame.center
        let (from, way) = (start.rotated(by: -rotation, around: center), d.rotated(by: -rotation, around: .zero))
        let reach = outlineReach(from, way) ?? frame.reach(from: from, toward: way)
        return Point(x: start.x + d.x * reach, y: start.y + d.y * reach)
    }

    /// How many times `d` it is to the outline. `nil` for what fills its frame, or when the line misses it.
    private func outlineReach(_ start: Point, _ d: Point) -> Double? {
        guard case .shape(let shape) = content, shape.container != true, frame.width > 0, frame.height > 0 else {
            return nil
        }
        // In unit coordinates of the frame, where lengths differ, but not how many times `d` it is.
        var from = Point(x: (start.x - frame.x) / frame.width, y: (start.y - frame.y) / frame.height)
        var way = Point(x: d.x / frame.width, y: d.y / frame.height)
        if shape.flipHorizontal == true { (from.x, way.x) = (1 - from.x, -way.x) }
        if shape.flipVertical == true { (from.y, way.y) = (1 - from.y, -way.y) }
        switch shape.kind {
        case .rectangle, .roundedRectangle: return nil
        case .ellipse:
            // Where |from + t way - middle| is a half.
            let (px, py) = (from.x - 0.5, from.y - 0.5)
            let (a, b) = (way.x * way.x + way.y * way.y, px * way.x + py * way.y)
            let root = b * b - a * (px * px + py * py - 0.25)
            return a > 0 && root >= 0 ? (root.squareRoot() - b) / a : nil
        case .heart: return Shape.Kind.heartOutline.reach(from: from, toward: way)
        case .custom: return shape.path?.reach(from: from, toward: way)
        default:
            guard let corners = shape.kind.corners else { return nil }
            return zip(corners, corners.dropFirst() + corners.prefix(1))
                .compactMap { Point.crossing(from, way, $0, $1) }.max()
        }
    }
}

private extension Point {
    /// How many times `d` it is from `p` to the side from `a` to `b`, if the line gets there.
    static func crossing(_ p: Self, _ d: Self, _ a: Self, _ b: Self) -> Double? {
        let side = b - a
        let cross = d.x * side.y - d.y * side.x
        guard cross != 0 else { return nil }
        let (t, along) = (
            ((a.x - p.x) * side.y - (a.y - p.y) * side.x) / cross, ((a.x - p.x) * d.y - (a.y - p.y) * d.x) / cross
        )
        return t > -1e-9 && (-1e-9...1 + 1e-9).contains(along) ? max(0, t) : nil
    }
}

private extension [PathElement] {
    /// The furthest crossing, so that a line does not end at a hole or a line inside.
    func reach(from p: Point, toward d: Point) -> Double? {
        var (last, start) = (Point.zero, Point.zero)
        var best: Double?
        func look(at a: Point, _ b: Point) {
            if let t = Point.crossing(p, d, a, b) { best = Swift.max(best ?? t, t) }
        }
        for element in self {
            let controls = element.controls
            if case .move = element, let first = controls.first {
                (last, start) = (first, first)
                continue
            }
            guard let end = controls.last else {
                look(at: last, start)
                last = start
                continue
            }
            let steps = controls.count > 1 ? 16 : 1
            var before = last
            for step in 1...steps {
                let next = Self.point(at: Double(step) / Double(steps), of: [last] + controls)
                look(at: before, next)
                before = next
            }
            last = end
        }
        return best
    }
}

private extension Rect {
    func reach(from p: Point, toward d: Point) -> Double {
        let x = d.x == 0 ? .infinity : ((d.x > 0 ? maxX : minX) - p.x) / d.x
        let y = d.y == 0 ? .infinity : ((d.y > 0 ? maxY : minY) - p.y) / d.y
        let reach = min(x, y)
        return reach.isFinite ? max(0, reach) : 0
    }
}
