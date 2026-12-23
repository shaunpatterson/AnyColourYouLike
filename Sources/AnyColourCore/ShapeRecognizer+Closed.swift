import Foundation

extension ShapeRecognizer {
    /// A stroke that ends where it began.
    struct Outline {
        let points: [Point]
        let box: Rect
        let length: Double
        var size: Double { min(box.width, box.height) }
    }

    private struct Candidate {
        let kind: Shape.Kind
        /// Vertices in unit coordinates of the box.
        let unit: [Point]
        var flipHorizontal = false
        var flipVertical = false
    }

    /// Smaller outlines than this are more likely to be handwriting than one of the less common shapes.
    private static let minimumSize = 24.0

    static func closed(_ outline: Outline, stroke: Stroke) -> Shape? {
        let box = outline.box
        let perimeter = 2 * (box.width + box.height)
        let loop = outline.points.resampled(count: 96)
        let vertices = corners(loop, tolerance: 0.07 * outline.size)
        func shape(_ kind: Shape.Kind, frame: Rect = box) -> Shape {
            Shape(kind: kind, frame: frame, fill: nil, stroke: stroke.color, lineWidth: stroke.points[0].width)
        }
        // A pentagram crosses itself, so it is longer than other outlines.
        if outline.size > minimumSize, outline.length < 1.6 * perimeter, let flipped = star(vertices) {
            var star = shape(.star, frame: starFrame(box, flipped: flipped))
            star.flipVertical = flipped ? true : nil
            return star
        }
        guard outline.length < 1.3 * perimeter else { return nil }

        let plain = plainKind(outline)
        if outline.size > minimumSize {
            let ideal = min(
                error(loop, box.corners, size: outline.size),
                error(loop, ellipse.map { box.at($0) }, size: outline.size))
            func fits(_ found: Double) -> Bool { found < 0.04 && found < 0.6 * ideal }
            let scored = candidates(box).map { candidate in
                (candidate, error(loop, candidate.unit.map { box.at($0) }, size: outline.size))
            }
            if let (best, found) = scored.min(by: { $0.1 < $1.1 }), fits(found) {
                var result = shape(best.kind)
                result.flipHorizontal = best.flipHorizontal ? true : nil
                result.flipVertical = best.flipVertical ? true : nil
                return result
            }
            // Three corners make a triangle of some other lean, and never a rectangle or ellipse.
            if vertices.count == 3 {
                guard error(loop, vertices, size: outline.size) < 0.04 else { return nil }
                var triangle = shape(.custom)
                triangle.path = unitPath(vertices, in: box)
                return triangle
            }
        }
        return plain.map { shape($0) }
    }

    /// Rectangle or ellipse, by the mean distance of the stroke from each ideal relative to size.
    private static func plainKind(_ outline: Outline) -> Shape.Kind? {
        let box = outline.box
        var rectangle = 0.0
        var round = 0.0
        for p in outline.points {
            rectangle += min(
                abs(p.x - box.minX), abs(p.x - box.maxX), abs(p.y - box.minY), abs(p.y - box.maxY))
            let radial = hypot((p.x - box.midX) / (box.width / 2), (p.y - box.midY) / (box.height / 2))
            round += abs(radial - 1) * outline.size / 2
        }
        guard min(rectangle, round) / Double(outline.points.count) / outline.size < 0.08 else { return nil }
        return rectangle < round ? .rectangle : .ellipse
    }

    // MARK: Templates

    private static let ellipse = (0..<64).map { i in
        let angle = Double(i) / 64 * 2 * .pi
        return Point(x: 0.5 + 0.5 * cos(angle), y: 0.5 + 0.5 * sin(angle))
    }

    private static func candidates(_ box: Rect) -> [Candidate] {
        let up = [Point(x: 0.5, y: 0), Point(x: 1, y: 1), Point(x: 0, y: 1)]
        let right = [Point(x: 0, y: 0), Point(x: 1, y: 1), Point(x: 0, y: 1)]
        let diamond = [Point(x: 0.5, y: 0), Point(x: 1, y: 0.5), Point(x: 0.5, y: 1), Point(x: 0, y: 0.5)]
        var result = [
            Candidate(kind: .diamond, unit: diamond),
            Candidate(kind: .triangle, unit: up),
            Candidate(kind: .triangle, unit: up.map { Point(x: $0.x, y: 1 - $0.y) }, flipVertical: true),
        ]
        for (horizontal, vertical) in [(false, false), (true, false), (false, true), (true, true)] {
            let unit = right.map { Point(x: horizontal ? 1 - $0.x : $0.x, y: vertical ? 1 - $0.y : $0.y) }
            result.append(
                Candidate(kind: .rightTriangle, unit: unit, flipHorizontal: horizontal, flipVertical: vertical))
        }
        for radius in [0.22, 0.32] {
            result.append(Candidate(kind: .roundedRectangle, unit: rounded(box, radius: radius)))
        }
        return result
    }

    /// A rectangle with circular corners, `radius` being a fraction of the shorter side.
    private static func rounded(_ box: Rect, radius: Double) -> [Point] {
        let r = radius * min(box.width, box.height)
        let (rx, ry) = (r / box.width, r / box.height)
        let centres = [(1 - rx, ry), (1 - rx, 1 - ry), (rx, 1 - ry), (rx, ry)]
        return centres.enumerated().flatMap { quarter, centre in
            (0...8).map { step in
                let angle = (Double(quarter - 1) + Double(step) / 8) * .pi / 2
                return Point(x: centre.0 + rx * cos(angle), y: centre.1 + ry * sin(angle))
            }
        }
    }

    /// Mean distance between the stroke and a closed polygon, both ways, relative to `size`.
    private static func error(_ loop: [Point], _ polygon: [Point], size: Double) -> Double {
        let ideal = polygon + polygon.prefix(1)
        let drawn = loop + loop.prefix(1)
        let out = loop.reduce(0) { $0 + ideal.distance(from: $1) }
        let back = ideal.resampled(count: loop.count).reduce(0) { $0 + drawn.distance(from: $1) }
        return (out + back) / Double(2 * loop.count) / size
    }

    private static func unitPath(_ vertices: [Point], in box: Rect) -> [PathElement] {
        let unit = vertices.map { box.map($0, to: Rect(x: 0, y: 0, width: 1, height: 1)) }
        return unit.enumerated().map { i, p in
            i == 0 ? PathElement.move(x: p.x, y: p.y) : .line(x: p.x, y: p.y)
        } + [.close]
    }

    // MARK: Corners

    /// The vertices of a closed outline, by Ramer–Douglas–Peucker starting at its most outlying point.
    static func corners(_ loop: [Point], tolerance: Double) -> [Point] {
        let middle = loop.centroid
        guard let start = loop.indices.max(by: { loop[$0].distance(to: middle) < loop[$1].distance(to: middle) })
        else { return [] }
        var ring = Array(loop[start...] + loop[..<start])
        let first = ring[0]
        let far = ring.indices.max { ring[$0].distance(to: first) < ring[$1].distance(to: first) } ?? 0
        ring.append(first)
        var result = simplified(ring[...far], tolerance) + simplified(ring[far...], tolerance)
        // Drop vertices that crowd a neighbour or barely turn.
        var i = 0
        while result.count > 3, i < result.count {
            let next = result[(i + 1) % result.count]
            if result[i].distance(to: next) < 2 * tolerance || abs(turn(result, at: i)) < 25 * .pi / 180 {
                result.remove(at: i)
                i = 0
            } else {
                i += 1
            }
        }
        return result
    }

    /// The points that keep the polyline within `tolerance`, leaving out the last one.
    private static func simplified(_ points: ArraySlice<Point>, _ tolerance: Double) -> [Point] {
        guard let first = points.first, let last = points.last, points.count > 1 else { return [] }
        let off = { (i: Int) in distance(from: points[i], toSegment: first, last) }
        guard let split = points.indices.max(by: { off($0) < off($1) }), off(split) > tolerance else { return [first] }
        return simplified(points[...split], tolerance) + simplified(points[split...], tolerance)
    }

    /// The signed change of direction at a vertex of a closed polygon.
    private static func turn(_ polygon: [Point], at i: Int) -> Double {
        let count = polygon.count
        let into = polygon[i] - polygon[(i + count - 1) % count]
        let out = polygon[(i + 1) % count] - polygon[i]
        return atan2(into.x * out.y - into.y * out.x, into.x * out.x + into.y * out.y)
    }

    // MARK: Star

    /// For a five-pointed star, drawn as an outline or a pentagram, whether it points down.
    private static func star(_ vertices: [Point]) -> Bool? {
        guard vertices.count == 5 || vertices.count == 10 else { return nil }
        let middle = vertices.centroid
        let radii = vertices.map { $0.distance(to: middle) }
        let turns = vertices.indices.map { turn(vertices, at: $0) }
        let tips: [Int]
        if vertices.count == 5 {
            // A pentagram winds twice round its middle; a pentagon only once.
            guard abs(turns.reduce(0, +)) > 3 * .pi else { return nil }
            tips = Array(vertices.indices)
        } else {
            let even = Array(stride(from: 0, to: 10, by: 2))
            let odd = Array(stride(from: 1, to: 10, by: 2))
            let sum = { (indices: [Int]) in indices.reduce(0) { $0 + radii[$1] } }
            let inner: [Int]
            (tips, inner) = sum(even) > sum(odd) ? (even, odd) : (odd, even)
            let ratio = sum(inner) / sum(tips)
            guard ratio > 0.2, ratio < 0.68, tips.allSatisfy({ turns[$0] * turns[inner[0]] < 0 }),
                inner.allSatisfy({ turns[$0] * turns[inner[0]] > 0 })
            else { return nil }
        }
        let reach = tips.map { radii[$0] }
        guard let least = reach.min(), let most = reach.max(), most < 1.6 * least else { return nil }
        // Degrees of one point from straight up, folded into the star's five-fold symmetry.
        let tip = vertices[tips[0]] - middle
        let tilt = (atan2(tip.x, -tip.y) * 180 / .pi).remainder(dividingBy: 72)
        return abs(tilt) > 18
    }

    /// The frame whose star outline fills `box`: the outline itself does not reach the edges of its frame.
    private static func starFrame(_ box: Rect, flipped: Bool) -> Rect {
        let half = 0.5 * sin(2 * .pi / 5)
        let bottom = 0.5 + 0.5 * cos(.pi / 5)
        let width = box.width / (2 * half)
        let height = box.height / bottom
        let top = flipped ? 1 - bottom : 0
        return Rect(x: box.x - (0.5 - half) * width, y: box.y - top * height, width: width, height: height)
    }
}

private extension Rect {
    var corners: [Point] {
        [Point(x: minX, y: minY), Point(x: maxX, y: minY), Point(x: maxX, y: maxY), Point(x: minX, y: maxY)]
    }

    /// The board position of a point given in unit coordinates of this rectangle.
    func at(_ unit: Point) -> Point { Point(x: x + unit.x * width, y: y + unit.y * height) }
}
