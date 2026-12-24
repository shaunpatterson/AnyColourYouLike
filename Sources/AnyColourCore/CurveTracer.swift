import Foundation

/// Finds the lines that show an equation, in an area with its corner at the origin and y pointing down.
///
/// Whatever the formula, the work is bounded: it stops at a number of steps, not of points, because a formula may be
/// long. Where a curve changes faster than anything can show, as `sin(1000x)` does, what comes out is a dense band.
struct CurveTracer {
    /// How far a line may be from the curve, in points. Small enough for a graph enlarged ten times.
    private static let tolerance = 0.03
    /// Beyond the edge nothing is seen, but a line has to go on until its end is out of sight.
    private static let margin = 4.0
    private static let workLimit = 400_000
    private static let pointLimit = 10_000
    private static let levels = 11
    /// Halves a gap of a thousandth of a point until only a real jump is left.
    private static let halvings = 24
    /// Off the middle, so that no wave repeats in step with the samples.
    private static let middle = 0.45

    let scale: GraphScale
    let width: Double
    let height: Double

    /// Lines that do not touch, each from one end to the other.
    func lines(of equation: Equation) -> [[Point]] {
        switch equation.form {
        case .function(let formula):
            var graph = Tracing(self, FormulaCalculator(formula), steps: formula.steps.count)
            return graph.lines()
        case .relation(let formula):
            var contour = ContourTracer(self, FormulaCalculator(formula), steps: formula.steps.count)
            return contour.lines()
        }
    }
}

private extension CurveTracer {
    /// One point of the curve: where it is across, in the units of the axis, and where that is in the area. The height
    /// is not a number where the formula has no value.
    struct Sample {
        var value: Double
        var point: Point

        var isMissing: Bool { point.y.isNaN }
    }

    /// The curve of a function while it is being worked out.
    struct Tracing {
        private let tracer: CurveTracer
        private var calculator: FormulaCalculator
        /// How many more points may be worked out.
        private var left: Int
        private var samples: [Sample] = []
        /// Whether the curve between a sample and the next is not yet known to be straight.
        private var isOpen: [Bool] = []

        init(_ tracer: CurveTracer, _ calculator: FormulaCalculator, steps: Int) {
            (self.tracer, self.calculator) = (tracer, calculator)
            left = min(CurveTracer.pointLimit, CurveTracer.workLimit / max(1, steps))
        }

        private mutating func sample(_ value: Double) -> Sample {
            left -= 1
            let (x, y) = (tracer.scale.x, tracer.scale.y)
            let height = (y.to - calculator.value(x: value, y: .nan)) / y.size * tracer.height
            return Sample(
                value: value,
                point: Point(
                    x: (value - x.from) / x.size * tracer.width,
                    // Not a number stays so.
                    y: height > 1e9 ? 1e9 : height < -1e9 ? -1e9 : height))
        }

        mutating func lines() -> [[Point]] {
            let x = tracer.scale.x
            let count = max(16, min(Int(max(60, min(400, tracer.width / 2))), left / 8))
            for i in 0...count { samples.append(sample(x.from + x.size * Double(i) / Double(count))) }
            isOpen = Array(repeating: true, count: count)
            var level = 0
            while level < CurveTracer.levels, refine() { level += 1 }
            let seen = tracer.visible(joined())
            // More would be more of the same color, and take long to draw.
            let isBand = Double(seen.reduce(0) { $0 + $1.count }) > 4 * tracer.width
            return isBand ? tracer.banded(seen.map(tracer.thinned)) : seen
        }

        /// Puts a sample into every gap that needs one. All at once or none, so that what is too much to draw is drawn
        /// as roughly on the left as on the right. False when there is no more to do.
        private mutating func refine() -> Bool {
            let needed = isOpen.count(where: \.self)
            guard needed > 0, needed <= left else { return false }
            var next: [Sample] = []
            var stillOpen: [Bool] = []
            next.reserveCapacity(samples.count + needed)
            stillOpen.reserveCapacity(samples.count + needed)
            for i in isOpen.indices {
                let (a, b) = (samples[i], samples[i + 1])
                next.append(a)
                guard isOpen[i] else {
                    stillOpen.append(false)
                    continue
                }
                let between = sample(a.value + (b.value - a.value) * CurveTracer.middle)
                next.append(between)
                let isRough = !tracer.isStraight(a.point, between.point, b.point)
                stillOpen += [isRough, isRough]
            }
            next.append(samples[samples.count - 1])
            (samples, isOpen) = (next, stillOpen)
            return true
        }

        // MARK: Jumps and ends

        /// The samples as lines, broken where the curve is.
        private mutating func joined() -> [[Point]] {
            for i in isOpen.indices where isOpen[i] {
                isOpen[i] = tracer.mayHaveGap(between: samples[i].point, samples[i + 1].point)
            }
            // Too many gaps to look into are a band that hides them.
            let looks = isOpen.count(where: \.self) * CurveTracer.halvings <= left
            var lines: [[Point]] = []
            var line: [Point] = []
            func end() {
                // Not the single point after a jump at the very edge.
                if let first = line.first, let last = line.last, last.x - first.x > 1e-6 { lines.append(line) }
                line = []
            }
            for i in samples.indices {
                if !samples[i].isMissing { line.append(samples[i].point) }
                guard i < isOpen.count else { break }
                let (a, b) = (samples[i], samples[i + 1])
                if a.isMissing, b.isMissing { continue }
                guard isOpen[i], looks else {
                    if a.isMissing || b.isMissing { end() }
                    continue
                }
                guard let (before, after) = gap(from: a, to: b) else { continue }
                if !before.isMissing { line.append(before.point) }
                end()
                if !after.isMissing { line.append(after.point) }
            }
            end()
            return lines
        }

        /// The last point before a break and the first one after it, or `nil` when the curve is only steep.
        private mutating func gap(from start: Sample, to end: Sample) -> (Sample, Sample)? {
            var (a, b) = (start, end)
            let height = (a.point.y - b.point.y).magnitude
            for _ in 0..<CurveTracer.halvings {
                let between = sample((a.value + b.value) / 2)
                if between.value <= a.value || between.value >= b.value { break }
                let isAfter: Bool
                if a.isMissing || b.isMissing {
                    isAfter = between.isMissing == a.isMissing
                } else if between.isMissing {
                    return (a, b)
                } else {
                    let (first, second) = (between.point.y - a.point.y, between.point.y - b.point.y)
                    isAfter = second.magnitude > first.magnitude
                }
                if isAfter { a = between } else { b = between }
                // Halving a curve that goes on brings its ends together. A jump stays as high as it is.
                if (a.point.y - b.point.y).magnitude < height * 0.3 { return nil }
            }
            return (a, b)
        }
    }

    /// Whether all between these heights is above the area, or all below it.
    func isHidden(from one: Double, to other: Double) -> Bool {
        max(one, other) < -Self.margin || min(one, other) > height + Self.margin
    }

    /// Whether a line between two points close together could be a false one.
    func mayHaveGap(between a: Point, _ b: Point) -> Bool {
        if a.y.isNaN || b.y.isNaN { return a.y.isNaN != b.y.isNaN }
        return (a.y - b.y).magnitude > Self.tolerance && !isHidden(from: a.y, to: b.y)
    }

    func isStraight(_ a: Point, _ between: Point, _ b: Point) -> Bool {
        let missing = [a, between, b].count(where: \.y.isNaN)
        if missing > 0 { return missing == 3 }
        if isHidden(from: a.y, to: b.y), isHidden(from: a.y, to: between.y) { return true }
        let share = (between.x - a.x) / (b.x - a.x)
        let off = (between.y - a.y - share * (b.y - a.y)).magnitude
        if off <= Self.tolerance { return true }
        // A steep curve may be far off in height and still lie on the line. At a jump, the point between is level with
        // one of the ends.
        let rise = (between.y - a.y) / (b.y - a.y)
        return rise > 0.25 && rise < 0.65 && off * (b.x - a.x) <= Self.tolerance * a.distance(to: b)
    }
}

// MARK: Leaving out what cannot be seen

private extension CurveTracer {
    /// The parts of the lines between the top and the bottom, and a little beyond.
    func visible(_ lines: [[Point]]) -> [[Point]] {
        let (top, bottom) = (-Self.margin, height + Self.margin)
        var result: [[Point]] = []
        for line in lines {
            var part: [Point] = []
            for (a, b) in zip(line, line.dropFirst()) {
                guard !isHidden(from: a.y, to: b.y) else {
                    if part.count > 1 { result.append(part) }
                    part = []
                    continue
                }
                func cut(_ p: Point) -> Point {
                    let y = min(max(p.y, top), bottom)
                    return y == p.y ? p : Point(x: a.x + (b.x - a.x) * (y - a.y) / (b.y - a.y), y: y)
                }
                if part.isEmpty { part.append(cut(a)) }
                part.append(cut(b))
                if b.y < top || b.y > bottom {
                    result.append(part)
                    part = []
                }
            }
            if part.count > 1 { result.append(part) }
        }
        return result
    }

    /// Lines that begin and end within the same point across, as thousands of those of `tan(1000000x)` do, become a
    /// single one there, from the highest place to the lowest.
    func banded(_ lines: [[Point]]) -> [[Point]] {
        var result: [[Point]] = []
        // Where the last line is, if it is all within one point.
        var last: Double?
        for line in lines {
            let column = line[0].x.rounded(.down)
            guard line[line.count - 1].x.rounded(.down) == column else {
                result.append(line)
                last = nil
                continue
            }
            let heights = (line + (last == column ? result.removeLast() : [])).map(\.y)
            let x = min(column + 0.5, width)
            result.append([Point(x: x, y: heights.min() ?? 0), Point(x: x, y: heights.max() ?? 0)])
            last = column
        }
        return result
    }

    /// In every point across, only where a line is highest and lowest.
    func thinned(_ line: [Point]) -> [Point] {
        var result: [Point] = []
        var start = 0
        while start < line.count {
            let column = line[start].x.rounded(.down)
            let end = line[start...].firstIndex { $0.x.rounded(.down) != column } ?? line.count
            let highest = (start..<end).min { line[$0].y < line[$1].y } ?? start
            let lowest = (start..<end).max { line[$0].y < line[$1].y } ?? start
            result.append(line[min(highest, lowest)])
            if highest != lowest { result.append(line[max(highest, lowest)]) }
            start = end
        }
        return result
    }
}
