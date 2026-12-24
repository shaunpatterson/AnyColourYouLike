import Foundation

/// Finds where a formula in `x` and `y` is zero: it looks at the corners of small squares, and where the sign changes
/// along an edge, the curve crosses it.
struct ContourTracer {
    private static let workLimit = 600_000
    /// The sides of the squares, in points.
    private static let side = 3.0
    /// Closes in on the place where a line crosses an edge.
    private static let halvings = 8

    private let tracer: CurveTracer
    private var calculator: FormulaCalculator
    /// How many squares there are.
    private let columns: Int
    private let rows: Int
    /// How many more points may be worked out to close in.
    private var left: Int
    /// The formula at the corners, row by row.
    private var values: [Double] = []
    /// Where a line crosses the edge that goes right from each corner, and then the one that goes down.
    private var crossings: [Point?] = []
    /// The one or two edges that the line goes to from each edge.
    private var links: [(Int, Int)] = []

    init(_ tracer: CurveTracer, _ calculator: FormulaCalculator, steps: Int) {
        (self.tracer, self.calculator) = (tracer, calculator)
        let limit = Double(min(20_000, Self.workLimit / max(1, steps)))
        let square = max(Self.side, (tracer.width * tracer.height / limit).squareRoot())
        columns = Int(min(max(tracer.width / square, 2), limit / 4))
        rows = Int(min(max(tracer.height / square, 2), limit / Double(columns)))
        left = Int(limit)
    }

    private func place(_ column: Double, _ row: Double) -> Point {
        Point(x: column / Double(columns) * tracer.width, y: row / Double(rows) * tracer.height)
    }

    private mutating func value(at p: Point) -> Double {
        let (x, y) = (tracer.scale.x, tracer.scale.y)
        return calculator.value(x: x.from + p.x / tracer.width * x.size, y: y.to - p.y / tracer.height * y.size)
    }

    mutating func lines() -> [[Point]] {
        for row in 0...rows {
            for column in 0...columns { values.append(value(at: place(Double(column), Double(row)))) }
        }
        findCrossings()
        links = Array(repeating: (-1, -1), count: crossings.count)
        for row in 0..<rows {
            for column in 0..<columns { linkEdges(ofSquareAt: column, row) }
        }
        return joined()
    }

    private func corner(_ column: Int, _ row: Int) -> Int { row * (columns + 1) + column }

    // MARK: Edges

    private mutating func findCrossings() {
        crossings = Array(repeating: nil, count: 2 * values.count)
        for row in 0...rows {
            for column in 0...columns {
                let here = corner(column, row)
                let start = place(Double(column), Double(row))
                if column < columns {
                    crossings[here] = crossing(
                        start, values[here], place(Double(column + 1), Double(row)), values[here + 1])
                }
                if row < rows {
                    crossings[here + values.count] = crossing(
                        start, values[here], place(Double(column), Double(row + 1)), values[here + columns + 1])
                }
            }
        }
    }

    /// Where the formula is zero between two corners, unless it only jumps past zero, as `1/x` does.
    private mutating func crossing(_ a: Point, _ atA: Double, _ b: Point, _ atB: Double) -> Point? {
        guard !atA.isNaN, !atB.isNaN, (atA < 0) != (atB < 0) else { return nil }
        var (low, high, atLow, atHigh) = (a, b, atA, atB)
        if left >= Self.halvings {
            left -= Self.halvings
            for _ in 0..<Self.halvings {
                let middle = Point(x: (low.x + high.x) / 2, y: (low.y + high.y) / 2)
                let there = value(at: middle)
                if there.isNaN { return nil }
                if (there < 0) == (atLow < 0) {
                    (low, atLow) = (middle, there)
                } else {
                    (high, atHigh) = (middle, there)
                }
            }
            if max(atLow.magnitude, atHigh.magnitude) > 0.5 * max(atA.magnitude, atB.magnitude) { return nil }
        }
        let share = atLow == atHigh ? 0.5 : atLow / (atLow - atHigh)
        return Point(x: low.x + (high.x - low.x) * share, y: low.y + (high.y - low.y) * share)
    }

    // MARK: Squares

    private mutating func linkEdges(ofSquareAt column: Int, _ row: Int) {
        let here = corner(column, row)
        let (top, bottom) = (here, here + columns + 1)
        let (before, after) = (here + values.count, here + 1 + values.count)
        let crossed = [top, after, bottom, before].filter { crossings[$0] != nil }
        if crossed.count == 2 { link(crossed[0], crossed[1]) }
        guard crossed.count == 4 else { return }
        // Two lines go through. The middle tells which corners they cut off.
        let middle = value(at: place(Double(column) + 0.5, Double(row) + 0.5))
        if (middle < 0) == (values[here] < 0) {
            link(top, after)
            link(bottom, before)
        } else {
            link(top, before)
            link(after, bottom)
        }
    }

    private mutating func link(_ a: Int, _ b: Int) {
        for (from, to) in [(a, b), (b, a)] {
            if links[from].0 < 0 { links[from].0 = to } else { links[from].1 = to }
        }
    }

    // MARK: Lines

    /// Follows the links: first from the ends of lines, and what is left goes round.
    private func joined() -> [[Point]] {
        var isDone = Array(repeating: false, count: links.count)
        var lines: [[Point]] = []
        func follow(from start: Int) {
            var line: [Point] = []
            var (last, next) = (start, start)
            while next >= 0, !isDone[next] {
                isDone[next] = true
                last = next
                if let point = crossings[next] { line.append(point) }
                let (one, other) = links[next]
                next = one >= 0 && !isDone[one] ? one : other
            }
            let isRound = line.count > 2 && (links[last].0 == start || links[last].1 == start)
            if isRound { line.append(line[0]) }
            if line.count > 1 { lines.append(line) }
        }
        for i in links.indices where links[i].0 >= 0 && links[i].1 < 0 && !isDone[i] { follow(from: i) }
        for i in links.indices where links[i].0 >= 0 && !isDone[i] { follow(from: i) }
        return lines
    }
}
