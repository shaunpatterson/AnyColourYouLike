import Foundation

/// Works out where each stroke of some handwriting would go if it were written more evenly.
///
/// Letters are only ever moved, leant and resized whole. That keeps their shapes the writer's own.
struct Neatener {
    /// Where to move each stroke of writing, by its place among those given.
    private(set) var moves: [Int: Stroke.Transform] = [:]
    private(set) var letterHeight = 0.0

    private var lines: [WritingLine] = []
    private var habits = WritingHabits.unknown

    /// A slope this steep was meant, and stays.
    private static let deliberateSlope = 0.3
    private static let slopeSlack = 0.005
    private static let dropSlack = 0.05
    /// A gap this many times the usual one was meant, and stays.
    private static let deliberateGap = 2.5
    private static let gapSlack = 0.1
    /// Writing smaller than this, in board units, is damage.
    private static let smallest = 0.01

    init(_ marks: [WritingMark]) {
        let rows = WritingRows(marks)
        guard rows.height > Self.smallest, let found = Self.measure(rows) else { return }
        (lines, habits) = found
        letterHeight = habits.height
        place()
    }

    // MARK: Measuring

    private static func measure(_ rows: WritingRows) -> ([WritingLine], WritingHabits)? {
        let unit = rows.height
        var page: [WritingLine] = []
        var tops: [Double] = []
        for row in rows.rows {
            let turns = row.bodies.map { $0.mark.turns(over: WritingLine.turn * unit) }
            let line = WritingLine(row, height: unit, feet: turns.map(\.feet))
            tops += turns.flatMap(\.tops).map { line.base($0.x) - $0.y }
            page.append(line)
        }
        // A short line is only writing in the company of a longer one.
        guard page.contains(where: \.isCertain) else { return nil }
        let paths = rows.rows.flatMap { $0.bodies.map(\.mark.points) }
        let lean = Slopes(paths).lean(around: 0) ?? 0
        guard var usual = WritingHabits(tops: tops, unit: unit, lean: lean) else { return nil }
        let letters = zip(rows.rows, page).map { WritingLine.letters($0, on: $1.base, habits: usual) }
        let gap = WritingLine.wordGap(
            letters.flatMap { InkGap.between($0.map(\.span)).map(\.width) }, height: usual.height)
        for i in page.indices {
            page[i].words = WritingLine.words(letters[i], gap: gap)
            page[i].measure(usual, unit: unit)
        }
        // Words of all sizes blur the usual heights, which are clearer once each word is nearer its size.
        if let clearer = WritingHabits(tops: page.flatMap { $0.grownTops(unit) }, unit: unit, lean: lean) {
            usual = clearer
            for i in page.indices { page[i].measure(usual, unit: unit) }
        }
        // Some letters grow and others shrink; the writing as a whole does neither.
        let growth = page.flatMap(\.words).flatMap(\.letters).map(\.growth).median ?? 1
        for i in page.indices { page[i].shrink(by: growth) }
        return (page, usual)
    }

    // MARK: Placing

    /// The line each line of writing should stand on.
    private func targets() -> [Baseline] {
        let climb = lines.filter(\.isCertain).map(\.base.slope).median ?? 0
        let isMeant = abs(climb) > Self.deliberateSlope
        let removed = isMeant ? 0 : climb.beyond(Self.slopeSlack)
        let left = lines.compactMap(\.words.first?.start).min() ?? 0
        return lines.map { line in
            let slope = isMeant ? climb : line.base.slope - line.base.slope.beyond(Self.slopeSlack)
            let start = line.words.first?.start ?? 0
            // Lines that start further in are measured from the same margin, or levelling them all would bring
            // some closer together.
            return Baseline(slope: slope, offset: line.base(start) - removed * (start - left) - slope * start)
        }
    }

    private mutating func place() {
        let targets = self.targets()
        let gaps = lines.flatMap { line in
            zip(line.words, line.words.dropFirst()).map { $1.start - $0.end }
        }
        let rough = gaps.median ?? 0
        let usualGap = gaps.filter { $0 <= Self.deliberateGap * rough }.median ?? rough
        var spacing = LineSpacing(height: habits.height)
        for i in lines.indices.sorted(by: { targets[$0].offset < targets[$1].offset }) {
            var placed: [(mark: WritingMark, move: Stroke.Transform)] = []
            for (letter, move) in set(lines[i], on: targets[i], usualGap: usualGap) {
                for body in letter.bodies { placed += ([body.mark] + body.extras).map { ($0, move) } }
            }
            let drop = spacing.drop(for: placed)
            for (mark, var move) in placed {
                move.ty += drop
                moves[mark.index] = move
            }
        }
    }

    /// Sets a line letter by letter, from where it started.
    private func set(
        _ line: WritingLine, on target: Baseline, usualGap: Double
    ) -> [(WritingLine.Letter, Stroke.Transform)] {
        var result: [(WritingLine.Letter, Stroke.Transform)] = []
        guard var edge = line.words.first?.start else { return [] }
        var end = edge
        for (index, word) in line.words.enumerated() {
            if index > 0 {
                let gap = word.start - end
                let isMeant = gap > Self.deliberateGap * usualGap
                edge += isMeant ? gap : gap - (gap - usualGap).beyond(Self.gapSlack * usualGap)
                end = word.start
            }
            for letter in word.letters {
                let width = letter.span.upperBound - letter.span.lowerBound
                let start = edge + (letter.span.lowerBound - end) * letter.growth
                let middle = start + width * letter.growth / 2
                result.append((letter, move(letter, lean: word.lean, from: line.base, to: target, at: middle)))
                (edge, end) = (start + width * letter.growth, letter.span.upperBound)
            }
        }
        return result
    }

    private func move(
        _ letter: WritingLine.Letter, lean: Double, from base: Baseline, to target: Baseline, at middle: Double
    ) -> Stroke.Transform {
        let drop = letter.base(letter.middle) - base(letter.middle)
        let foot = target(middle) + drop - drop.beyond(Self.dropSlack * habits.height)
        let climb = letter.isJoined ? target.slope : 0
        func moved(_ p: Point) -> Point {
            let up = letter.base(p.x) - p.y
            let x = middle + letter.growth * (p.x - lean * up - letter.middle + habits.lean * up)
            return Point(x: x, y: foot + climb * (x - middle) - letter.growth * up)
        }
        // Every step above is linear, so three points say it all.
        let origin = Point(x: letter.middle, y: letter.base(letter.middle))
        let o = moved(origin)
        let (x, y) = (moved(origin + Point(x: 1, y: 0)) - o, moved(origin + Point(x: 0, y: 1)) - o)
        return Stroke.Transform(
            a: x.x, b: x.y, c: y.x, d: y.y, tx: o.x - x.x * origin.x - y.x * origin.y,
            ty: o.y - x.y * origin.x - y.y * origin.y)
    }
}

/// Keeps lines apart, going down the page: moving each to its own line must not bring them together.
private struct LineSpacing {
    private struct Column {
        var before = -Double.infinity
        var after = -Double.infinity
    }

    private static let columnWidth = 0.5
    /// In units of the height of a small letter.
    private static let margin = 0.15
    private static let least = 0.05

    let height: Double
    /// The lowest ink so far in each column of the page, before and after moving.
    private var ink: [Int: Column] = [:]

    init(height: Double) { self.height = height }

    /// How much further down the next line has to go.
    mutating func drop(for moves: [(mark: WritingMark, move: Stroke.Transform)]) -> Double {
        var before = Double.infinity
        var after = Double.infinity
        for (mark, move) in moves {
            for p in mark.points {
                let q = move(p)
                for x in column(p.x) - 1...column(p.x) + 1 {
                    if let above = ink[x] { before = min(before, p.y - above.before) }
                }
                for x in column(q.x) - 1...column(q.x) + 1 {
                    if let above = ink[x] { after = min(after, q.y - above.after) }
                }
            }
        }
        // Lines that were already closer than this stay as close, but never touch.
        let wanted = min(Self.margin * height, max(Self.least * height, before))
        let drop = after.isFinite ? max(0, wanted - after) : 0
        for (mark, move) in moves {
            for p in mark.points {
                let q = move(p)
                ink[column(p.x), default: Column()].before = max(ink[column(p.x)]?.before ?? -.infinity, p.y)
                ink[column(q.x), default: Column()].after = max(ink[column(q.x)]?.after ?? -.infinity, q.y + drop)
            }
        }
        return drop
    }

    private func column(_ x: Double) -> Int { Int((x / (Self.columnWidth * height)).rounded(.down)) }
}
