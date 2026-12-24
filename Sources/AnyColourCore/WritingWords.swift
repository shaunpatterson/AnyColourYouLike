import Foundation

extension WritingLine {
    private static let touching = 0.3
    /// The gap that starts a new word when the gaps themselves do not show it, in small letter heights.
    private static let usualWordGap = 0.6
    private static let wordGaps = 0.25...1.3
    private static let clearJump = 0.2
    /// A letter wider than this is several joined up.
    private static let widest = 2.0

    /// Puts together the strokes that make up a letter: those above one another.
    static func letters(_ row: WritingRows.Row, on base: Baseline, habits: WritingHabits) -> [Letter] {
        let pieces = row.bodies.map { body in
            Letter(bodies: [body], span: span(body.mark, on: base, lean: habits.lean, height: habits.height))
        }
        var letters: [Letter] = []
        for piece in pieces.sorted(by: { $0.span.lowerBound < $1.span.lowerBound }) {
            guard let last = letters.last, belongs(piece, to: last, height: habits.height) else {
                letters.append(piece)
                continue
            }
            letters[letters.count - 1].bodies += piece.bodies
            letters[letters.count - 1].span =
                last.span.lowerBound...max(last.span.upperBound, piece.span.upperBound)
        }
        for i in letters.indices {
            let width = letters[i].span.upperBound - letters[i].span.lowerBound
            letters[i].isJoined = width > widest * habits.height
        }
        return letters
    }

    /// Where the ink is, sideways, once it no longer leans. Tails and flags reach over their neighbours, so only the
    /// part level with the small letters counts.
    static func span(_ mark: WritingMark, on base: Baseline, lean: Double, height: Double) -> ClosedRange<Double> {
        let band = -0.15 * height...1.25 * height
        var inside: [Double] = []
        for p in mark.points {
            let up = base(p.x) - p.y
            if band.contains(up) { inside.append(p.x - lean * up) }
        }
        if let low = inside.min(), let high = inside.max() { return low...high }
        return mark.box.minX...mark.box.maxX
    }

    /// Whether a stroke is part of the letter before it: it overlaps, or a bar runs through both.
    private static func belongs(_ piece: Letter, to letter: Letter, height: Double) -> Bool {
        let shared = letter.span.upperBound - piece.span.lowerBound
        let narrower = min(
            letter.span.upperBound - letter.span.lowerBound, piece.span.upperBound - piece.span.lowerBound)
        if shared >= touching * max(narrower, touching * height) { return true }
        return (letter.bodies + piece.bodies).contains { body in
            body.extras.contains { bar in
                letter.bodies.contains { $0.mark.box.distance(to: bar.box) == 0 }
                    && piece.bodies.contains { $0.mark.box.distance(to: bar.box) == 0 }
            }
        }
    }

    /// The gap from which on a new word starts, judged from every gap on the page.
    static func wordGap(_ gaps: [Double], height: Double) -> Double {
        let sorted = gaps.map { $0 / height }.sorted()
        var best = (jump: clearJump, middle: usualWordGap)
        for (a, b) in zip(sorted, sorted.dropFirst()) where wordGaps.contains((a + b) / 2) && b - a > best.jump {
            best = (b - a, (a + b) / 2)
        }
        return best.middle * height
    }

    static func words(_ letters: [Letter], gap: Double) -> [Word] {
        let cuts = InkGap.between(letters.map(\.span)).filter { $0.width >= gap }.map(\.at)
        var words = [Word](repeating: Word(letters: []), count: cuts.count + 1)
        for letter in letters { words[cuts.count { $0 <= letter.span.lowerBound }].letters.append(letter) }
        return words
    }
}

/// Empty space between pieces of ink on a line.
struct InkGap {
    /// Where the next piece starts.
    var at: Double
    var width: Double

    /// The gaps between `spans`, which are in order of where they start.
    static func between(_ spans: [ClosedRange<Double>]) -> [Self] {
        guard var reach = spans.first?.upperBound else { return [] }
        var gaps: [Self] = []
        for span in spans.dropFirst() {
            if span.lowerBound > reach { gaps.append(Self(at: span.lowerBound, width: span.lowerBound - reach)) }
            reach = max(reach, span.upperBound)
        }
        return gaps
    }
}
