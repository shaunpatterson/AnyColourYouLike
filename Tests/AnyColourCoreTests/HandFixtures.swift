import AnyColourCore
import Foundation

/// Someone writing by hand, as evenly or unevenly as asked. Everything is in units of a small letter's height.
struct Writer {
    var size = 20.0
    /// How far the line climbs or falls for each unit along it.
    var climb = 0.0
    /// The line's ups and downs.
    var wave = 0.0
    var lean = 0.15
    // How much these vary, either way.
    var leanSpread = 0.0
    var sizeSpread = 0.0
    var dropSpread = 0.0
    var gapSpread = 0.0
    var tremble = 0.0
    var lineHeight = 3.6
    var wordGap = 1.1
    var joined = false
    var ink = "com.apple.ink.pen"

    static let wobbly = Self(
        climb: 0.05, wave: 0.18, leanSpread: 0.22, sizeSpread: 0.2, dropSpread: 0.14, gapSpread: 0.45, tremble: 0.02)

    /// A point of a stroke, and where that point is in the letter itself.
    struct Spot {
        var stroke, point: Int
        var home: Point
    }

    /// A letter on the page: which strokes it is and the letter they were made from.
    struct Written {
        var line, word: Int
        var letter: Character
        var points: [Spot] = []
    }

    /// A point of the letter, and where it is on the page.
    struct Mark {
        var home, place: Point
        /// The letter it belongs to, counting from the start of the page.
        var letter: Int
    }

    struct Page {
        var strokes: [Stroke] = []
        var letters: [Written] = []
    }

    func write(_ lines: [String]) -> Page { write(lines, seed: 1) }

    func write(_ lines: [String], seed: UInt64) -> Page { write(lines, at: .zero, seed: seed) }

    func write(_ lines: [String], at origin: Point, seed: UInt64) -> Page {
        var random = SeededRandom(seed: seed)
        func vary(_ spread: Double) -> Double { spread == 0 ? 0 : .random(in: -spread...spread, using: &random) }
        var page = Page()
        for (row, text) in lines.enumerated() {
            var x = 0.0
            for (index, word) in text.split(separator: " ").enumerated() {
                if index > 0 { x += wordGap + vary(gapSpread) }
                let (wordLean, wordSize, wordDrop) = (lean + vary(leanSpread), 1 + vary(sizeSpread), vary(dropSpread))
                var run: [Mark] = []
                var later: [[Mark]] = []
                for letter in word {
                    let own = wordSize * (1 + vary(sizeSpread / 3))
                    let drop = wordDrop + vary(dropSpread / 2)
                    page.letters.append(Written(line: row, word: index, letter: letter))
                    let strokes = (HandLetters.strokes[letter] ?? []).map { stroke in
                        HandLetters.path(stroke).map { p in
                            let (across, up) = (x + (p.x + wordLean * p.y) * own, p.y * own)
                            let line = Double(row) * lineHeight + climb * across + wave * sin(across / 5) + drop
                            let place = Point(
                                x: origin.x + (across + vary(tremble)) * size,
                                y: origin.y + (line - up + vary(tremble)) * size)
                            return Mark(home: p, place: place, letter: page.letters.count - 1)
                        }
                    }
                    // Joined-up writing goes back for its dots and crosses.
                    if joined { run += strokes.first ?? [] }
                    later += joined ? Array(strokes.dropFirst()) : strokes
                    x += HandLetters.width(letter) * own + 0.28
                }
                for stroke in [run] + later where !stroke.isEmpty { add(stroke, to: &page) }
            }
        }
        return page
    }

    private func add(_ run: [Mark], to page: inout Page) {
        let points = run.enumerated().map { i, p in
            StrokePoint(
                x: p.place.x, y: p.place.y, timeOffset: Double(i) / 100, width: 4 + 0.8 * sin(Double(i) / 4), height: 4,
                opacity: 1, force: 0.5 + 0.4 * sin(Double(i) / 4), azimuth: 0.3, altitude: 1, secondaryScale: 1,
                threshold: 0)
        }
        for (i, p) in run.enumerated() {
            page.letters[p.letter].points.append(Spot(stroke: page.strokes.count, point: i, home: p.home))
        }
        page.strokes.append(Stroke(inkType: ink, color: .black, createdAt: 0, randomSeed: 7, points: points))
    }
}
