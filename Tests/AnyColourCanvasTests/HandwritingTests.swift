import AnyColourCore
import CoreGraphics
import CoreText
import Foundation
import Testing

@testable import AnyColourCanvas

/// Block capitals and digits as pen paths in a box 6 wide and 10 tall.
private let glyphs: [Character: [[(Double, Double)]]] = [
    "H": [[(0, 0), (0, 10)], [(6, 0), (6, 10)], [(0, 5), (6, 5)]],
    "E": [[(6, 0), (0, 0), (0, 10), (6, 10)], [(0, 5), (5, 5)]],
    "L": [[(0, 0), (0, 10), (6, 10)]],
    "O": [[(2, 0), (4, 0), (6, 2), (6, 8), (4, 10), (2, 10), (0, 8), (0, 2), (2, 0)]],
    "T": [[(0, 0), (6, 0)], [(3, 0), (3, 10)]],
    "A": [[(0, 10), (3, 0), (6, 10)], [(1.3, 6), (4.7, 6)]],
    "1": [[(1, 2), (3, 0), (3, 10)], [(1, 10), (5, 10)]],
    "2": [[(0, 2), (2, 0), (4, 0), (6, 2), (6, 4), (0, 10), (6, 10)]],
    "+": [[(3, 2), (3, 8)], [(0, 5), (6, 5)]],
    "=": [[(0, 3.5), (6, 3.5)], [(0, 6.5), (6, 6.5)]],
    "4": [[(4, 10), (4, 0), (0, 7), (6, 7)]],
]

/// Writes `text` with a letter height of `height` points, sampled densely enough that the spline keeps corners.
private func write(
    _ text: String, at origin: (x: Double, y: Double) = (0, 0), height: Double = 60, ink: String = "com.apple.ink.pen",
    color: RGBA = .black
) -> [Stroke] {
    let unit = height / 10
    var strokes: [Stroke] = []
    for (column, character) in text.enumerated() {
        for path in glyphs[character] ?? [] {
            var points: [StrokePoint] = []
            for (from, to) in zip(path, path.dropFirst()) {
                for step in 0...12 {
                    let t = Double(step) / 12
                    points.append(
                        StrokePoint(
                            x: origin.x + (Double(column) * 9 + from.0 + (to.0 - from.0) * t) * unit,
                            y: origin.y + (from.1 + (to.1 - from.1) * t) * unit,
                            timeOffset: Double(points.count) / 100, width: 4, height: 4, opacity: 1, force: 1,
                            azimuth: 0, altitude: .pi / 2, secondaryScale: 1, threshold: 0))
                }
            }
            strokes.append(Stroke(inkType: ink, color: color, createdAt: 0, randomSeed: 1, points: points))
        }
    }
    return strokes
}

private func typed(_ lines: [String]) throws -> CGImage {
    let space = try #require(CGColorSpace(name: CGColorSpace.sRGB))
    let context = try #require(
        CGContext(
            data: nil, width: 600, height: 120 * lines.count, bitsPerComponent: 8, bytesPerRow: 0, space: space,
            bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue))
    context.setFillColor(CGColor(gray: 1, alpha: 1))
    context.fill(CGRect(x: 0, y: 0, width: context.width, height: context.height))
    let font = CTFontCreateWithName("Helvetica" as CFString, 64, nil)
    for (index, text) in lines.enumerated() {
        let attributed = NSAttributedString(
            string: text, attributes: [NSAttributedString.Key(kCTFontAttributeName as String): font])
        context.textPosition = CGPoint(x: 40, y: context.height - 90 - 120 * index)
        CTLineDraw(CTLineCreateWithAttributedString(attributed), context)
    }
    return try #require(context.makeImage())
}

private func squashed(_ text: String) -> String {
    text.uppercased().filter { !$0.isWhitespace }
}

struct HandwritingTests {
    @Test func nothingWrittenReadsAsNothing() async throws {
        #expect(try await Handwriting.recognize([]).isEmpty)
        let pointless = Stroke(inkType: "com.apple.ink.pen", color: .black, createdAt: 0, randomSeed: 1, points: [])
        #expect(try await Handwriting.recognize([pointless]).isEmpty)
        let dot = try #require(try typed(["x"]).cropping(to: CGRect(x: 0, y: 0, width: 1, height: 1)))
        #expect(try await Handwriting.recognize(image: dot).isEmpty)
    }

    @Test func damagedStrokesAreSkippedRatherThanCrashing() async throws {
        var endless = write("L")
        endless[0].points[3].x = .infinity
        var unplaced = write("L")
        unplaced[0].transform.tx = .nan
        var distant = write("L")
        distant[0].points[0].y = 1e300
        #expect(try await Handwriting.recognize(endless + unplaced + distant).isEmpty)
        let read = try await Handwriting.recognize(write("HELLO") + endless + unplaced + distant)
        #expect(squashed(read) == "HELLO")
    }

    @Test func readsRenderedTextTopToBottom() async throws {
        let read = try await Handwriting.recognize(image: typed(["Buy oat milk", "Call the dentist"]))
        #expect(read.lowercased() == "buy oat milk\ncall the dentist")
    }

    @Test(arguments: [20.0, 60, 400])
    func readsBlockLettersAtAnySize(height: Double) async throws {
        let read = try await Handwriting.recognize(write("HELLO", height: height))
        #expect(squashed(read) == "HELLO")
    }

    @Test func readsInkOfAnyColourAndTool() async throws {
        let strokes = write("HOTEL", ink: "com.apple.ink.marker", color: RGBA(r: 1, g: 1, b: 1, a: 0.1))
        #expect(squashed(try await Handwriting.recognize(strokes)) == "HOTEL")
    }

    @Test func linesComeBackTopToBottomWhateverOrderTheyWereWritten() async throws {
        let strokes = write("HOTEL", at: (0, 150)) + write("HELLO")
        let lines = try await Handwriting.recognize(strokes).split(separator: "\n").map { squashed(String($0)) }
        #expect(lines == ["HELLO", "HOTEL"])
    }

    @Test func aWrittenSumCanBeAnswered() async throws {
        let read = try await Handwriting.recognize(write("12+4="))
        #expect(Arithmetic.answer(for: read) == "16")
    }
}
