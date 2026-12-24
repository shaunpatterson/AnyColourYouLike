import Foundation

/// Working out how each word and letter differs from the writer's habits.
extension WritingLine {
    // In units of the height of a small letter.
    private static let farthestWord = 0.9
    private static let sameLine = 0.18
    private static let nearLine = 0.4
    /// Ink needed before the lean of a word is trusted half way.
    private static let leanInk = 1.2
    private static let leanSlack = 0.04

    private static let feetForSlope = 4
    private static let slopeSlack = 0.015
    private static let steepestWord = 0.35

    // As logarithms of a height.
    private static let likelyOdds = 0.25
    private static let growths = stride(from: -0.3, through: 0.3, by: 0.02)
    private static let growthCost = 1.5
    /// What it takes to believe that a word has no small letters at all.
    private static let onlyTall = 0.6
    private static let sizeSlack = 0.025
    private static let growthLimit = 0.65...1.5

    /// Measures every word against `habits`.
    mutating func measure(_ habits: WritingHabits, unit: Double) {
        for i in words.indices {
            stand(&words[i], height: habits.height, unit: unit)
            straighten(&words[i], habits)
            scale(&words[i], habits, unit: unit)
        }
    }

    private static func feet(_ letter: Letter, unit: Double) -> [Point] {
        letter.bodies.flatMap { $0.mark.turns(over: Self.turn * unit).feet }
    }

    /// Wiggles in the ink smaller than this share of a stroke's height are not a turn of the pen.
    static let turn = 0.25

    /// Finds the line each letter of a word stands on.
    private func stand(_ word: inout Word, height: Double, unit: Double) {
        let feet = word.letters.map { Self.feet($0, unit: unit) }
        let drops = feet.joined().map { $0.y - base($0.x) }.filter { abs($0) < Self.farthestWord * height }
        let shift = Mode(of: drops, reach: Self.sameLine * height, preferring: 0)?.value ?? 0
        for i in word.letters.indices {
            let letter = word.letters[i]
            let near = feet[i].filter { abs($0.y - base($0.x) - shift) < Self.nearLine * height }
            guard let across = Rect(around: near) else {
                word.letters[i].base = Baseline(slope: 0, offset: base(letter.middle) + shift)
                continue
            }
            let level = near.reduce(0) { $0 + $1.y } / Double(near.count)
            guard letter.isJoined else {
                word.letters[i].base = Baseline(slope: 0, offset: level)
                continue
            }
            // Only a joined-up word shows a climb of its own; a shorter one climbs as its line does.
            let climbs = near.count >= Self.feetForSlope && across.width > 2 * height
            let slope = (climbs ? Baseline(through: near).slope : base.slope)
                .clamped(to: -Self.steepestWord...Self.steepestWord).beyond(Self.slopeSlack)
            let middle = near.reduce(0) { $0 + $1.x } / Double(near.count)
            word.letters[i].base = Baseline(slope: slope, offset: level - slope * middle)
        }
    }

    /// Finds how far a word leans, and where its letters are once it does not.
    private func straighten(_ word: inout Word, _ habits: WritingHabits) {
        // Upright strokes of a climbing word lean back, so it is levelled first.
        let slopes = Slopes(
            word.letters.flatMap { letter in
                letter.bodies.map { body in
                    body.mark.points.map { Point(x: $0.x, y: $0.y - letter.base.slope * $0.x) }
                }
            })
        let trust = slopes.height / (slopes.height + Self.leanInk * habits.height)
        let extra = (slopes.lean(around: habits.lean) ?? habits.lean) - habits.lean
        word.lean = habits.lean + extra.beyond(Self.leanSlack) * trust
        for i in word.letters.indices {
            let letter = word.letters[i]
            let spans = letter.bodies.map {
                Self.span($0.mark, on: letter.base, lean: word.lean, height: habits.height)
            }
            let low = spans.reduce(Double.infinity) { min($0, $1.lowerBound) }
            word.letters[i].span = low...max(low, spans.reduce(-.infinity) { max($0, $1.upperBound) })
        }
    }

    /// Finds how much a word as a whole, and then each letter printed by itself, should grow or shrink.
    private func scale(_ word: inout Word, _ habits: WritingHabits, unit: Double) {
        let heights = word.letters.flatMap { $0.tops(unit) }.filter { $0 > Self.nearLine * habits.height }
        func misfit(_ growth: Double) -> Double {
            let grown = heights.map { $0 * exp(growth) }
            let hasSmall = grown.contains { abs(log($0 / habits.height)) < Self.likelyOdds / 2 }
            return grown.reduce(Self.growthCost * abs(growth) + (hasSmall ? 0 : Self.onlyTall)) { sum, height in
                sum + min(Self.likelyOdds, abs(habits.shortfall(height)))
            }
        }
        let growth = (Self.growths.min { misfit($0) < misfit($1) } ?? 0).beyond(Self.sizeSlack)
        for i in word.letters.indices {
            let letter = word.letters[i]
            var own = 0.0
            if isCertain, !letter.isJoined, let box = Rect(around: letter.bodies.lazy.flatMap(\.mark.points)) {
                let height = letter.base(letter.middle) - box.minY
                let short = height > 0 ? habits.shortfall(height * exp(growth)) : 0
                if abs(short) < Self.likelyOdds { own = short.beyond(Self.sizeSlack) }
            }
            word.letters[i].growth = exp(growth + own).clamped(to: Self.growthLimit)
        }
    }

    mutating func shrink(by factor: Double) {
        for i in words.indices {
            for j in words[i].letters.indices { words[i].letters[j].growth /= factor }
        }
    }

    /// How far above the line the pen turned, with every letter at its new size.
    func grownTops(_ unit: Double) -> [Double] {
        words.flatMap(\.letters).flatMap { letter in letter.tops(unit).map { $0 * letter.growth } }
    }
}

private extension WritingLine.Letter {
    func tops(_ unit: Double) -> [Double] {
        bodies.flatMap { $0.mark.turns(over: WritingLine.turn * unit).tops }.map { base($0.x) - $0.y }
    }
}
