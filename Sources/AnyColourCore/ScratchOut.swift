import Foundation

/// Tells a quick back-and-forth scribble, meant to cross something out, from writing and drawing.
public enum ScratchOut {
    /// Sweeps one way or the other. A `z` has three, a `w` four and an `m` five.
    private static let minimumPasses = 6

    /// `minimumSize` is the shortest sweep that counts, in board units, so that small shading is left alone.
    public static func isScratch(_ stroke: Stroke, minimumSize: Double) -> Bool {
        // The marker sweeps back and forth to highlight, so it never erases.
        guard stroke.inkType != "com.apple.ink.marker", let first = stroke.points.first, let last = stroke.points.last,
            last.timeOffset - first.timeOffset <= 2.5
        else { return false }
        let points = stroke.boardPoints
        guard let axis = sweepAxis(points) else { return false }
        let sweeps = passes(points.map { $0.x * axis.x + $0.y * axis.y })
        guard sweeps.count >= minimumPasses else { return false }
        let mean = sweeps.reduce(0, +) / Double(sweeps.count)
        guard mean >= minimumSize else { return false }
        let across = points.map { $0.y * axis.x - $0.x * axis.y }
        let drift = (across.max() ?? 0) - (across.min() ?? 0)
        // Up-and-down sweeps are also how joined letters are written, which advance much faster.
        let upright = abs(axis.y) > abs(axis.x)
        return drift <= mean * (upright ? 0.18 * Double(sweeps.count) : 1.5)
    }

    /// The direction most of the stroke runs along, either way; `nil` if it wanders in all directions.
    static func sweepAxis(_ points: [Point]) -> Point? {
        // Doubling each segment's angle makes opposite directions add up instead of cancelling.
        var (cosine, sine, length) = (0.0, 0.0, 0.0)
        for (a, b) in zip(points, points.dropFirst()) {
            let d = b - a
            let l = hypot(d.x, d.y)
            guard l > 0 else { continue }
            cosine += (d.x * d.x - d.y * d.y) / l
            sine += 2 * d.x * d.y / l
            length += l
        }
        guard length > 0, hypot(cosine, sine) > 0.6 * length else { return nil }
        let angle = atan2(sine, cosine) / 2
        return Point(x: cos(angle), y: sin(angle))
    }

    /// The lengths of the runs between reversals, ignoring wobbles under a quarter of the whole extent.
    private static func passes(_ values: [Double]) -> [Double] {
        guard let low = values.min(), let high = values.max(), high > low, var start = values.first else { return [] }
        let back = (high - low) / 4
        var extreme = start
        var direction = 0.0
        var lengths: [Double] = []
        for value in values {
            if direction == 0 {
                if abs(value - start) >= back { (direction, extreme) = (value > start ? 1 : -1, value) }
            } else if (value - extreme) * direction > 0 {
                extreme = value
            } else if (extreme - value) * direction >= back {
                lengths.append(abs(extreme - start))
                (start, extreme, direction) = (extreme, value, -direction)
            }
        }
        if direction != 0 { lengths.append(abs(extreme - start)) }
        return lengths
    }
}

extension [Point] {
    var pathLength: Double { zip(self, dropFirst()).reduce(0) { $0 + $1.0.distance(to: $1.1) } }

    var centroid: Point {
        let sum = reduce(Point.zero, +)
        return Point(x: sum.x / Double(count), y: sum.y / Double(count))
    }

    /// Distance from `p` to the nearest part of this polyline.
    func distance(from p: Point) -> Double {
        guard count > 1 else { return first.map { $0.distance(to: p) } ?? .infinity }
        var best = Double.infinity
        for i in 1..<count { best = Swift.min(best, AnyColourCore.distance(from: p, toSegment: self[i - 1], self[i])) }
        return best
    }

    /// `count` points evenly spaced along this polyline, from its start to its end.
    func resampled(count: Int) -> [Point] {
        guard let first, let last, self.count > 1, count > 1 else { return self }
        let step = pathLength / Double(count - 1)
        guard step > 0 else { return [Point](repeating: first, count: count) }
        var result = [first]
        result.reserveCapacity(count)
        var walked = 0.0
        for (a, b) in zip(self, dropFirst()) {
            let length = a.distance(to: b)
            while result.count < count - 1, walked + length >= step * Double(result.count) {
                let t = length > 0 ? (step * Double(result.count) - walked) / length : 0
                result.append(Point(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t))
            }
            walked += length
        }
        while result.count < count { result.append(last) }
        return result
    }
}
