import Foundation

/// The strokes of a selection sorted into lines of writing. Whatever does not look like writing is left out.
struct WritingRows {
    /// A stroke tall enough to be a letter, or several joined up, with the dots and bars that go with it.
    struct Body {
        var mark: WritingMark
        var extras: [WritingMark] = []
    }

    struct Row {
        /// From left to right.
        var bodies: [Body]
    }

    /// Where a row was found to stand, and how far along it goes.
    private struct Found {
        var row: Row
        var base: Baseline
        var reach: ClosedRange<Double>

        init(_ row: Row, unit: Double) {
            let feet = row.bodies.flatMap { $0.mark.turns(over: WritingLine.turn * unit).feet }
            let low = row.bodies.reduce(Double.infinity) { min($0, $1.mark.box.minX) }
            let high = row.bodies.reduce(low) { max($0, $1.mark.box.maxX) }
            (self.row, base, reach) = (row, Baseline(under: feet, unit: unit), low...high)
        }

        /// Whether the other is a part of the same line, written a little higher or lower.
        func continues(_ other: Self, unit: Double) -> Bool {
            let low = max(other.reach.lowerBound, reach.lowerBound)
            let high = min(other.reach.upperBound, reach.upperBound)
            guard low - high < columnGap * unit else { return false }
            return abs(other.base((low + high) / 2) - base((low + high) / 2)) < sameLine * unit
        }
    }

    // All in units of the usual height of a stroke.
    private static let smallestBody = 0.4
    private static let largestBody = 3.2
    private static let frameHeight = 1.5
    private static let ruleWidth = 3.0
    /// How much of the line ahead and behind is compared.
    private static let window = 2.5
    /// A wider gap than this starts another column.
    private static let columnGap = 5.0
    private static let extraReach = 1.2
    /// Share of the lower height that must be level.
    private static let level = 0.2
    /// Lines closer than this are one line that jumped.
    private static let sameLine = 0.6
    /// Heights this far apart, as a factor, are the same size of writing.
    private static let sameSize = 1.6

    /// The usual height of a stroke that is not a dot or a bar.
    let height: Double
    private(set) var rows: [Row] = []

    init(_ marks: [WritingMark]) {
        height = Self.usualHeight(marks)
        guard height > 0 else { return }
        let unit = height
        var bodies = marks.filter { mark in
            (Self.smallestBody * unit...Self.largestBody * unit).contains(mark.box.height)
        }
        // Something drawn round other strokes is a frame, not a letter.
        bodies = bodies.filter { mark in
            mark.box.height < Self.frameHeight * unit || !mark.isClosed
                || !bodies.contains { $0.index != mark.index && mark.box.holds($0.box) }
        }
        let taken = Set(bodies.map(\.index))
        let small = marks.filter { mark in
            !taken.contains(mark.index) && mark.box.height < Self.smallestBody * unit
                && mark.box.width < Self.ruleWidth * unit
        }
        rows = Self.merged(Self.lines(bodies.map { Body(mark: $0) }, unit: unit), unit: unit)
        for mark in small { attach(mark) }
    }

    /// The height most strokes have, the larger of two that are as common.
    private static func usualHeight(_ marks: [WritingMark]) -> Double {
        let heights = marks.map(levelHeight).filter { $0 > 0 }
        guard let mode = Mode(of: heights.map(log), reach: log(sameSize), preferring: heights.map(log).max() ?? 0)
        else { return 0 }
        return exp(mode.value)
    }

    /// The height of a long joined-up word without its climb.
    private static func levelHeight(_ mark: WritingMark) -> Double {
        guard mark.box.width > 2 * mark.box.height else { return mark.box.height }
        let climb = Baseline(through: mark.points).slope
        return Rect(around: mark.points.map { Point(x: $0.x, y: $0.y - climb * $0.x) })?.height ?? 0
    }

    // MARK: Lines

    private static func lines(_ bodies: [Body], unit: Double) -> [Row] {
        var lines: [Row] = []
        // The last stretch of each line, to compare the next stroke with.
        var ends: [[Point]] = []
        for body in bodies.sorted(by: { $0.mark.box.minX < $1.mark.box.minX }) {
            let start = body.mark.box.minX
            let head = body.mark.points.filter { $0.x <= start + unit * window / 2 }
            let shares = ends.map { overlap(head, with: $0, from: start, unit: unit) }
            if let best = shares.indices.max(by: { shares[$0] < shares[$1] }), shares[best] > level {
                lines[best].bodies.append(body)
                let all = ends[best] + body.mark.points
                let reach = all.reduce(-Double.infinity) { max($0, $1.x) }
                ends[best] = all.filter { $0.x > reach - unit * 2 * window }
            } else {
                lines.append(Row(bodies: [body]))
                ends.append(body.mark.points)
            }
        }
        return lines
    }

    /// Puts back together a line that was taken for two because a word was written higher or lower.
    private static func merged(_ rows: [Row], unit: Double) -> [Row] {
        var result: [Found] = []
        for row in rows {
            var next = Found(row, unit: unit)
            while let index = result.firstIndex(where: { next.continues($0, unit: unit) }) {
                next = Found(Row(bodies: result.remove(at: index).row.bodies + next.row.bodies), unit: unit)
            }
            result.append(next)
        }
        return result.map(\.row)
    }

    /// How level the start of a stroke is with the line before it, from 0 to 1.
    private static func overlap(_ head: [Point], with end: [Point], from start: Double, unit: Double) -> Double {
        let before = end.filter { $0.x <= start + unit }
        let reach = before.reduce(-Double.infinity) { max($0, $1.x) }
        guard reach > start - unit * columnGap else { return 0 }
        guard let a = middle(before.filter { $0.x >= reach - unit * window }), let b = middle(head) else { return 0 }
        let shared = min(a.upperBound, b.upperBound) - max(a.lowerBound, b.lowerBound)
        let least = min(a.upperBound - a.lowerBound, b.upperBound - b.lowerBound)
        return least > 0 ? shared / least : 0
    }

    /// The heights most of the ink is at, without the ends of tall letters and tails.
    private static func middle(_ points: [Point]) -> ClosedRange<Double>? {
        let heights = points.map(\.y).sorted()
        guard let first = heights.first, let last = heights.last else { return nil }
        let cut = heights.count / 10
        let (low, high) = (heights[cut], heights[heights.count - 1 - cut])
        return low < high ? low...high : first...last
    }

    // MARK: Dots and bars

    /// Gives a dot, bar or comma to the nearest letter.
    private mutating func attach(_ mark: WritingMark) {
        var nearest = Self.extraReach * height
        var host: (row: Int, body: Int)?
        for (row, line) in rows.enumerated() {
            for (index, body) in line.bodies.enumerated() {
                let distance = body.mark.box.distance(to: mark.box)
                if distance < nearest { (nearest, host) = (distance, (row, index)) }
            }
        }
        if let host { rows[host.row].bodies[host.body].extras.append(mark) }
    }
}

extension Rect {
    func holds(_ other: Self) -> Bool {
        minX <= other.minX && minY <= other.minY && maxX >= other.maxX && maxY >= other.maxY
    }

    /// 0 when they touch.
    func distance(to other: Self) -> Double {
        hypot(
            max(0, other.minX - maxX, minX - other.maxX), max(0, other.minY - maxY, minY - other.maxY))
    }
}

/// A straight line that writing stands on.
struct Baseline {
    var slope: Double
    var offset: Double

    func callAsFunction(_ x: Double) -> Double { offset + slope * x }

    init(slope: Double, offset: Double) { (self.slope, self.offset) = (slope, offset) }

    /// Least squares; level when the points say nothing about the slope.
    init(through points: [Point]) {
        let count = Double(max(1, points.count))
        let middle = points.reduce(.zero, +)
        let (x, y) = (middle.x / count, middle.y / count)
        let across = points.reduce(0) { $0 + ($1.x - x) * ($1.x - x) }
        let along = points.reduce(0) { $0 + ($1.x - x) * ($1.y - y) }
        slope = across > 0 ? along / across : 0
        offset = y - slope * x
    }

    /// The line most `feet` stand on. Tails that hang below it, and strokes that end above it, do not count.
    init(under feet: [Point], unit: Double) {
        let climb = Self.usualSlope(feet, unit: unit)
        let offsets = feet.map { $0.y - climb * $0.x }
        let mode = Mode(of: offsets, reach: Self.narrow * unit, preferring: offsets.median ?? 0)
        self.init(slope: climb, offset: mode?.value ?? 0)
        for _ in 0..<2 {
            let close = feet.filter { abs($0.y - self($0.x)) < Self.near * unit }
            guard let box = Rect(around: close), close.count > 2, box.width > Self.longEnough * unit else { return }
            self = Self(through: close)
        }
    }

    private static let narrow = 0.2
    private static let near = 0.4
    private static let longEnough = 3.0
    private static let sample = 80
    private static let steepest = 1.0

    /// The median slope between feet that are not close together.
    private static func usualSlope(_ feet: [Point], unit: Double) -> Double {
        let step = max(1, feet.count / sample)
        let some = stride(from: 0, to: feet.count, by: step).map { feet[$0] }
        var slopes: [Double] = []
        for (i, a) in some.enumerated() {
            for b in some.dropFirst(i + 1) where abs(b.x - a.x) > longEnough * unit {
                slopes.append((b.y - a.y) / (b.x - a.x))
            }
        }
        return (slopes.median ?? 0).clamped(to: -steepest...steepest)
    }
}
