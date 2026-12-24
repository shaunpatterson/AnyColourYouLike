import Foundation

/// One line of writing cut into words and letters, and what is uneven about each.
struct WritingLine {
    /// A letter, or a run of joined-up ones.
    struct Letter {
        var bodies: [WritingRows.Body]
        /// Across the ink between the line and the top of the small letters, as if it did not lean.
        var span: ClosedRange<Double>
        var isJoined = false
        /// The line this letter stands on, wherever it was written.
        var base = Baseline(slope: 0, offset: 0)
        /// What to multiply its size by to match the others.
        var growth = 1.0

        var middle: Double { (span.lowerBound + span.upperBound) / 2 }
    }

    struct Word {
        var letters: [Letter]
        /// How far the letters lean: sideways for each unit up.
        var lean = 0.0
        var start: Double { letters.first?.span.lowerBound ?? 0 }
        var end: Double { letters.reduce(-.infinity) { max($0, $1.span.upperBound) } }
    }

    var words: [Word] = []
    let base: Baseline
    /// Whether there is enough on the line to say that it is writing.
    let isCertain: Bool

    private static let fewestLetters = 3
    private static let shortest = 1.5
    private static let straightest = 0.35
    private static let joinedWidth = 1.3

    init(_ row: WritingRows.Row, height: Double, feet: [[Point]]) {
        let all = feet.flatMap(\.self)
        let line = Baseline(under: all, unit: height)
        base = line
        let box = Rect(around: row.bodies.lazy.flatMap(\.mark.points)) ?? Rect(x: 0, y: 0, width: 0, height: 0)
        // Letters stand on a line. Parts of a picture do not.
        let missed = feet.compactMap { feet in feet.map { abs($0.y - line($0.x)) }.min() }.median ?? 0
        let printed = row.bodies.count >= Self.fewestLetters && box.width >= Self.shortest * height
        let joined = zip(row.bodies, feet).contains { body, feet in
            body.mark.box.width >= Self.joinedWidth * body.mark.box.height && feet.count >= Self.fewestLetters
        }
        isCertain = (printed || joined) && missed <= Self.straightest * height
    }
}

/// The writer's own habits, which every word is brought closer to.
struct WritingHabits {
    static let unknown = Self(height: 0, tall: 0, lean: 0)

    /// The height of small letters.
    var height: Double
    /// The height of tall ones.
    var tall: Double
    var lean: Double

    // As logarithms of a height.
    private static let sameHeight = 0.16
    private static let talls = 0.4...0.85
    private static let usualTall = 0.56
    private static let fewestTall = 3
    /// Tall letters have to be this much more common than small ones to be taken for them.
    private static let mostlyTall = 2
    private static let lowest = 0.35

    /// `tops` is how far above the line the pen turned, for every turn on the page.
    init?(tops: [Double], unit: Double, lean: Double) {
        let logs = tops.filter { $0 > Self.lowest * unit }.map(log)
        guard var small = Mode(of: logs, reach: Self.sameHeight, preferring: log(unit)) else { return nil }
        // A page of "l" and "t" has more tall letters than small ones.
        let below = logs.filter { Self.talls.contains(small.value - $0) }
        if let lower = Mode(of: below, reach: Self.sameHeight, preferring: small.value),
            lower.count * Self.mostlyTall > small.count
        {
            small = lower
        }
        let above = logs.filter { Self.talls.contains($0 - small.value) }
        let found = Mode(of: above, reach: Self.sameHeight, preferring: small.value + Self.usualTall)
        let ratio = found.flatMap { $0.count >= Self.fewestTall ? $0.value - small.value : nil } ?? Self.usualTall
        self.init(height: exp(small.value), tall: exp(small.value + ratio), lean: lean)
    }

    private init(height: Double, tall: Double, lean: Double) {
        (self.height, self.tall, self.lean) = (height, tall, lean)
    }

    /// How far, as a logarithm, a height is from the nearest usual one. Positive when it should grow.
    func shortfall(_ height: Double) -> Double {
        let (toSmall, toTall) = (log(self.height / height), log(tall / height))
        return abs(toSmall) < abs(toTall) ? toSmall : toTall
    }
}

/// The directions of the upright parts of some ink, each with the height it covers.
struct Slopes {
    private var parts: [(lean: Double, height: Double)] = []

    /// Parts further from upright than this are bars and joins.
    private static let flattest = 2.0
    private static let window = 0.7
    private static let rounds = 4

    init(_ paths: [[Point]]) {
        for path in paths {
            for (a, b) in zip(path, path.dropFirst()) {
                let (across, down) = (b.x - a.x, b.y - a.y)
                guard down != 0, abs(across) <= Self.flattest * abs(down) else { continue }
                parts.append((-across / down, abs(down)))
            }
        }
    }

    var height: Double { parts.reduce(0) { $0 + $1.height } }

    /// The usual lean, starting from a guess. Up and down strokes count alike, so that a "v" is upright.
    func lean(around guess: Double) -> Double? {
        var lean = guess
        for _ in 0..<Self.rounds {
            var (sum, total) = (0.0, 0.0)
            for part in parts where abs(part.lean - lean) < Self.window {
                sum += part.lean * part.height
                total += part.height
            }
            guard total > 0 else { return nil }
            lean = sum / total
        }
        return lean
    }
}
