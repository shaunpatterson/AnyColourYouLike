import Foundation

extension Stroke.Transform {
    func callAsFunction(_ p: Point) -> Point { Point(x: a * p.x + c * p.y + tx, y: b * p.x + d * p.y + ty) }

    /// Does `first`, then this.
    func after(_ first: Self) -> Self {
        let origin = self(Point(x: first.tx, y: first.ty))
        return Self(
            a: a * first.a + c * first.b, b: b * first.a + d * first.b, c: a * first.c + c * first.d,
            d: b * first.c + d * first.d, tx: origin.x, ty: origin.y)
    }

    /// `nil` when it squashes everything flat, or its numbers are damaged.
    var inverse: Self? {
        let area = a * d - b * c
        guard area.isFinite, abs(area) > 1e-9, tx.isFinite, ty.isFinite else { return nil }
        let turn = Self(a: d / area, b: -b / area, c: -c / area, d: a / area, tx: 0, ty: 0)
        let origin = turn(Point(x: tx, y: ty))
        return Self(a: turn.a, b: turn.b, c: turn.c, d: turn.d, tx: -origin.x, ty: -origin.y)
    }

    /// Only the turning and mirroring in this, undone. Writing that was rotated after it was written is upright
    /// again once this is applied.
    var upright: Self? {
        let (length, area) = (hypot(a, b), a * d - b * c)
        guard length > 0, length.isFinite, area != 0, area.isFinite else { return nil }
        let (x, y) = (a / length, b / length)
        let hand = area > 0 ? 1.0 : -1.0
        return Self(a: x, b: -y * hand, c: y, d: x * hand, tx: 0, ty: 0)
    }

    /// Whether both point the same way, to about a degree.
    func isAligned(with other: Self) -> Bool {
        let slack = 0.02
        return abs(a - other.a) < slack && abs(b - other.b) < slack && abs(c - other.c) < slack
            && abs(d - other.d) < slack
    }
}

/// One stroke of a piece of writing, turned upright.
struct WritingMark {
    /// Coordinates beyond this come from a damaged file, not from writing.
    private static let coordinateLimit = 1e7
    private static let closing = 0.3

    /// Its place among the strokes given.
    let index: Int
    let points: [Point]
    let box: Rect

    init?(_ stroke: Stroke, index: Int, upright: Stroke.Transform) {
        guard stroke.transform.inverse != nil else { return nil }
        let placement = upright.after(stroke.transform)
        points = stroke.points.map { placement(Point(x: $0.x, y: $0.y)) }
        guard points.allSatisfy({ abs($0.x) < Self.coordinateLimit && abs($0.y) < Self.coordinateLimit }),
            let extent = Rect(around: points)
        else { return nil }
        (self.index, box) = (index, extent)
    }

    /// The way most of the strokes are turned, undone. Strokes turned different ways are taken as they stand.
    static func upright(_ strokes: [Stroke]) -> Stroke.Transform {
        let turns = strokes.compactMap(\.transform.upright)
        guard let first = turns.first, turns.allSatisfy({ $0.isAligned(with: first) }) else { return .identity }
        return first
    }

    /// Whether the stroke comes back to where it began, as a circle or a box does.
    var isClosed: Bool {
        guard let first = points.first, let last = points.last else { return false }
        return first.distance(to: last) < Self.closing * hypot(box.width, box.height)
    }

    /// The highest and lowest places the pen turned at, passing over wiggles smaller than `size`.
    /// The ends of the stroke count, whichever they are.
    func turns(over size: Double) -> (tops: [Point], feet: [Point]) {
        guard var top = points.first else { return ([], []) }
        var foot = top
        var (tops, feet): ([Point], [Point]) = ([], [])
        var falling: Bool?
        for p in points {
            if p.y > foot.y { foot = p }
            if p.y < top.y { top = p }
            if falling != false, foot.y - p.y > size {
                feet.append(foot)
                (falling, top) = (false, p)
            } else if falling != true, p.y - top.y > size {
                tops.append(top)
                (falling, foot) = (true, p)
            }
        }
        if falling != false { feet.append(foot) }
        if falling != true { tops.append(top) }
        return (tops, feet)
    }
}

/// A value many others are close to.
struct Mode {
    var value: Double
    var count: Int

    /// Where most of `values` lie within `reach` either side. Between equals, the one nearest `preferred` wins.
    init?(of values: [Double], reach: Double, preferring preferred: Double) {
        let sorted = values.sorted()
        var found: Self?
        var (low, sum) = (0, 0.0)
        for (high, largest) in sorted.enumerated() {
            sum += largest
            while largest - sorted[low] > 2 * reach {
                sum -= sorted[low]
                low += 1
            }
            let next = Self(value: sum / Double(high - low + 1), count: high - low + 1)
            guard let old = found else {
                found = next
                continue
            }
            let nearer = abs(next.value - preferred) < abs(old.value - preferred)
            if next.count > old.count || next.count == old.count && nearer { found = next }
        }
        guard let mode = found else { return nil }
        self = mode
    }

    private init(value: Double, count: Int) { (self.value, self.count) = (value, count) }
}

extension [Double] {
    var median: Double? {
        guard !isEmpty else { return nil }
        let sorted = sorted()
        return (sorted[count / 2] + sorted[(count - 1) / 2]) / 2
    }
}

extension Double {
    /// Closer to zero by `slack`, stopping there: differences nobody would notice are left alone.
    func beyond(_ slack: Double) -> Double { self > 0 ? Swift.max(0, self - slack) : Swift.min(0, self + slack) }

    func clamped(to range: ClosedRange<Double>) -> Double {
        Swift.min(range.upperBound, Swift.max(range.lowerBound, self))
    }
}
