import Foundation
import Testing

@testable import AnyColourCore

private let page = ["the quick brown fox", "over a lazy dog by the river", "we did not expect rain today"]

/// The shortest way down from a line to the one below, over the whole page. Negative where they cross.
private func clearance(_ page: Writer.Page, _ strokes: [Stroke]) -> Double {
    let column = 4.0
    var lowest: [Int: [Int: Double]] = [:]
    var highest: [Int: [Int: Double]] = [:]
    for letter in page.letters {
        for p in letter.points {
            let place = strokes[p.stroke].boardPoints[p.point]
            let x = Int((place.x / column).rounded(.down))
            lowest[letter.line, default: [:]][x] = max(lowest[letter.line]?[x] ?? -.infinity, place.y)
            highest[letter.line, default: [:]][x] = min(highest[letter.line]?[x] ?? .infinity, place.y)
        }
    }
    return lowest.flatMap { line, ink in ink.compactMap { x, y in highest[line + 1]?[x].map { $0 - y } } }.min()
        ?? .infinity
}

private func farthest(_ a: [Stroke], _ b: [Stroke]) -> Double {
    zip(a, b).flatMap { a, b in zip(a.boardPoints, b.boardPoints).map { $0.distance(to: $1) } }.max() ?? 0
}

private func loop(_ box: Rect) -> Stroke {
    drawn(
        (0...40).map { i in
            let angle = Double(i) / 40 * 2 * .pi
            return Point(x: box.midX + box.width / 2 * cos(angle), y: box.midY + box.height / 2 * sin(angle))
        })
}

@Suite struct NeateningTests {
    @Test(arguments: [false, true])
    func wobblyWritingGetsMoreEven(joined: Bool) {
        var writer = Writer.wobbly
        writer.joined = joined
        for seed in 1...12 as ClosedRange<UInt64> {
            writer.climb = seed.isMultiple(of: 2) ? 0.05 : -0.08
            let written = writer.write(page, seed: seed)
            let neatening = Neatening(written.strokes)
            let before = Evenness(written, as: written.strokes)
            let half = Evenness(written, as: neatening.strokes(at: 0.5))
            let full = Evenness(written, as: neatening.strokes(at: 1))
            #expect(full.baseline < 0.4 * before.baseline, "seed \(seed)")
            #expect(full.lean < 0.9 * before.lean, "seed \(seed)")
            #expect(full.height < 0.9 * before.height, "seed \(seed)")
            #expect(full.gaps < 0.85 * before.gaps, "seed \(seed)")
            #expect(half.baseline < before.baseline && half.baseline > full.baseline, "seed \(seed)")
        }
    }

    @Test func noStrengthIsExactlyTheOriginal() {
        let strokes = Writer.wobbly.write(page).strokes
        #expect(Neatening(strokes).strokes(at: 0) == strokes)
    }

    @Test func onlyPlacesChange() {
        let strokes = Writer.wobbly.write(page).strokes
        var neat = Neatening(strokes).strokes(at: 1)
        #expect(neat != strokes)
        for i in neat.indices {
            for j in neat[i].points.indices {
                (neat[i].points[j].x, neat[i].points[j].y) = (strokes[i].points[j].x, strokes[i].points[j].y)
            }
        }
        #expect(neat == strokes, "pressure, thickness, colour, timing and grain are as they were written")
    }

    @Test(arguments: [false, true])
    func neatWritingBarelyMoves(joined: Bool) {
        var writer = Writer()
        writer.joined = joined
        for text in [page, ["happy happy puppy", "good egg yoghurt", "tiny little hill"], ["so we go", "to a"]] {
            let strokes = writer.write(text).strokes
            #expect(farthest(strokes, Neatening(strokes).strokes(at: 1)) < 0.35 * writer.size, "\(text)")
        }
    }

    /// Lines written close together, climbing so steeply that a line ends where the one above began.
    @Test(arguments: [false, true])
    func linesKeepTheirOrderAndNeverOverlap(joined: Bool) {
        var writer = Writer.wobbly
        writer.joined = joined
        writer.lineHeight = 3.1
        for seed in 1...12 as ClosedRange<UInt64> {
            writer.climb = seed.isMultiple(of: 2) ? 0.09 : -0.09
            let written = writer.write(page, seed: seed)
            #expect(clearance(written, written.strokes) > 0)
            let neatening = Neatening(written.strokes)
            for strength in [0.25, 0.5, 0.75, 1] {
                #expect(clearance(written, neatening.strokes(at: strength)) > 0, "seed \(seed) at \(strength)")
            }
        }
    }

    @Test func aDotStaysOverItsLetter() throws {
        let written = Writer.wobbly.write(["i did it in rain", "his bike is mine"], seed: 3)
        let neat = Neatening(written.strokes).strokes(at: 1)
        for letter in written.letters where letter.letter == "i" {
            let stem = try #require(letter.points.first)
            let dot = try #require(letter.points.last)
            let gap = neat[dot.stroke].boardPoints[0] - neat[stem.stroke].boardPoints[0]
            #expect(gap.y < -4 && gap.y > -14 && abs(gap.x) < 6, "\(gap)")
        }
    }

    @Test func writingThatWasTurnedIsNeatenedTheSameWay() {
        let strokes = Writer.wobbly.write(page, seed: 4).strokes
        let pivot = Point(x: 300, y: -40)
        for angle in [0.5, Double.pi / 2, 3] {
            func turned(_ strokes: [Stroke]) -> [Stroke] {
                strokes.map { stroke in
                    var stroke = stroke
                    stroke.rotate(by: angle, around: pivot)
                    return stroke
                }
            }
            let expected = turned(Neatening(strokes).strokes(at: 1))
            #expect(farthest(expected, Neatening(turned(strokes)).strokes(at: 1)) < 0.01, "turned by \(angle)")
        }
    }

    @Test func aSteepSlopeAndAWideGapAreKept() {
        var writer = Writer()
        writer.climb = -0.5
        let steep = writer.write(["going up in the world"])
        let slope = Evenness(steep, as: Neatening(steep.strokes).strokes(at: 1)).letters
        #expect(slope[slope.count - 1].drop - slope[0].drop < -0.4 * (slope[slope.count - 1].x - slope[0].x))

        let left = Writer.wobbly.write(["the quick brown fox", "over a lazy dog"], seed: 5).strokes
        let right = Writer.wobbly.write(["we did not", "expect rain"], at: Point(x: 900, y: 0), seed: 6).strokes
        let columns = Neatening(left + right).strokes(at: 1)
        let start = columns.dropFirst(left.count).map(\.bounds.minX).min() ?? 0
        #expect(abs(start - 900) < 20, "a second column stays where it is")
    }
}

@Suite struct NotWritingTests {
    private static let shapes: [(String, [Stroke])] = {
        func star(_ size: Double) -> [Point] {
            (0...5).map { i in
                let angle = Double(i * 2) * 2 * .pi / 5 - .pi / 2
                return Point(x: size * cos(angle), y: size * sin(angle))
            }
        }
        let spiral = (0...80).map { i in
            Point(x: Double(i) * cos(Double(i) / 6), y: Double(i) * sin(Double(i) / 6))
        }
        return [
            ("circle", [loop(Rect(x: 0, y: 0, width: 300, height: 280))]),
            ("box", [drawn([at(0, 0), at(300, 0), at(300, 200), at(0, 200), at(0, 0)])]),
            ("star", [drawn(star(150))]), ("spiral", [drawn(spiral)]),
            ("line", [drawn([at(0, 0), at(400, 60)])]),
            ("arrow", [drawn([at(0, 0), at(300, 0), at(270, -20)]), drawn([at(300, 0), at(270, 20)])]),
            ("dot", [drawn([at(0, 0), at(1, 0)])]),
            (
                "face",
                [
                    loop(Rect(x: 0, y: 0, width: 200, height: 200)), loop(Rect(x: 50, y: 60, width: 20, height: 20)),
                    loop(Rect(x: 130, y: 60, width: 20, height: 20)), drawn([at(50, 130), at(100, 160), at(150, 130)]),
                ]
            ),
        ]
    }()

    @Test(arguments: shapes) func drawingsAreLeftAlone(name: String, strokes: [Stroke]) {
        let neatening = Neatening(strokes)
        #expect(neatening.isEmpty, "\(name)")
        #expect(neatening.strokes(at: 1) == strokes)
    }

    @Test func aFrameAndAnUnderlineStayWhileTheWritingInsideIsNeatened() throws {
        let words = Writer.wobbly.write(page, seed: 2).strokes
        let box = try #require(Rect(around: words.flatMap(\.boardPoints)))
        let frame = loop(box.insetBy(-30))
        let underline = drawn([at(box.minX, box.maxY + 8), at(box.maxX, box.maxY + 8)])
        let neat = Neatening([frame] + words + [underline]).strokes(at: 1)
        #expect(neat.first == frame && neat.last == underline)
        #expect(farthest(words, Array(neat.dropFirst().dropLast())) > 5)
    }

    @Test func partlyErasedLettersKeepTheirMissingParts() throws {
        var strokes = Writer.wobbly.write(page, seed: 9).strokes
        let index = 5
        let line = strokes[index].points.map { Point(x: $0.x, y: $0.y) }
        let box = try #require(Rect(around: line))
        strokes[index].mask = Stroke.Mask(
            evenOdd: false,
            elements: [
                .move(x: box.minX - 1, y: box.minY - 1), .line(x: box.maxX + 1, y: box.minY - 1),
                .line(x: box.maxX + 1, y: box.midY), .line(x: box.minX - 1, y: box.midY), .close,
            ])
        let before = line.map { $0.isInside(corners(strokes[index])) }
        #expect(before.contains(true) && before.contains(false))
        for strength in [0.3, 1] {
            let neat = Neatening(strokes).strokes(at: strength)[index]
            #expect(neat.points != strokes[index].points)
            #expect(neat.points.map { Point(x: $0.x, y: $0.y).isInside(corners(neat)) } == before)
        }
    }

    private func corners(_ stroke: Stroke) -> [Point] {
        (stroke.mask?.elements ?? []).map(\.coordinates).filter { $0.count == 2 }.map { Point(x: $0[0], y: $0[1]) }
    }

    @Test func damagedStrokesAreLeftAsTheyAre() {
        let good = Writer.wobbly.write(page, seed: 7).strokes
        var endless = good[0]
        endless.points[1].x = .infinity
        var distant = good[0]
        distant.points[1].y = 1e300
        var flat = good[0]
        flat.transform = .init(a: 0, b: 0, c: 0, d: 0, tx: 5, ty: 5)
        var empty = good[0]
        empty.points = []
        let bad = [endless, distant, flat, empty]
        let neat = Neatening(good + bad).strokes(at: 1)
        #expect(neat.suffix(bad.count) == bad[...])
        #expect(neat.prefix(good.count) != good[...], "the rest is still neatened")
        #expect(Neatening(bad).isEmpty && Neatening([]).isEmpty)
    }
}
