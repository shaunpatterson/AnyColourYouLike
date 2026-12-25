import CoreText
import Foundation
import Testing

@testable import AnyColourCanvas
@testable import AnyColourCore

struct SequenceDrawingTests {
    /// Core cannot measure letters, so it guesses. A guess that is too small puts words on top of each other.
    @Test func wordsAreNoWiderThanTheRoomLeftForThem() {
        let samples = [
            "Ask for a code (client ID, redirect address, state)", "50 photos", "WWW MMM @@ %%", "illicit fjord",
            "1. Tap “Sign In”", "GET /api/v1/users?id=42&all=true", "Größe für Zoë: 89 €", "データを取得する", "👍🏽 done 🎉",
        ]
        for style in [SequenceSize.name, Connector.besideStyle, SequenceSize.note, SequenceSize.tag] {
            for sample in samples {
                let line = CTLineCreateWithAttributedString(BoardRenderer.attributed(sample, style))
                let real = CTLineGetTypographicBounds(line, nil, nil, nil)
                let guess = SequenceRuler.width(sample, style)
                #expect(real <= guess && guess < real * 1.8, "\(sample): \(real) in \(guess)")
            }
        }
    }

    /// Boxes are as high as the lines that are counted here, so there may not be more of them.
    @Test(arguments: [90.0, 170, 260])
    func wordsNeedNoMoreLinesThanThereIsRoomFor(room: Double) {
        let samples = [
            "", "One", "one\ntwo\n\nthree", "Checks the password against the one that is kept, and says no after five",
            "a b c d e f g h i j k l m n o p q r s t u v w x y z", "Donaudampfschifffahrtsgesellschaftskapitän",
            "See https://example.com/a/very/long/address/that/has/no/spaces/at/all for more",
        ]
        for sample in samples {
            let text = BoardRenderer.attributed(sample, SequenceSize.note)
            let path = CGPath(rect: CGRect(x: 0, y: 0, width: room, height: 9_000), transform: nil)
            let setter = CTFramesetterCreateWithAttributedString(text)
            let lines = CTFrameGetLines(CTFramesetterCreateFrame(setter, CFRange(), path, nil))
            let real = max(1, CFArrayGetCount(lines))
            let guess = SequenceRuler.wrapped(sample, SequenceSize.note, in: room)
            #expect((real...(real * 2)).contains(guess.count), "\(sample): \(real) and \(guess.count)")
            #expect(guess.width <= room && (sample.isEmpty || guess.width > 10), "\(sample): \(guess.width)")
        }
        let short = SequenceRuler.wrapped("One\nand two\nor", SequenceSize.note, in: room)
        let widest = SequenceRuler.width("and two", SequenceSize.note)
        #expect(abs(short.width - widest) < 1e-9 && short.count == 3)
        #expect(SequenceRuler.natural("One\nand two\nor", SequenceSize.note) == widest)
    }

    /// Red, green and blue from 0 to 255, at a place on the board.
    private func colors(_ line: Connector, dark: Bool, at places: [Point]) throws -> [[Int]] {
        let space = try #require(CGColorSpace(name: CGColorSpace.sRGB))
        let context = try #require(
            CGContext(
                data: nil, width: 200, height: 100, bitsPerComponent: 8, bytesPerRow: 800, space: space,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.translateBy(x: 0, y: 100)
        context.scaleBy(x: 1, y: -1)
        // What is behind the words.
        context.setFillColor(RGBA.green.cgColor)
        context.fill(CGRect(x: 0, y: 0, width: 200, height: 100))
        BoardRenderer(dark: dark).drawAlone([Item(content: .connector(line))], on: .white, in: context)
        let data = try #require(context.data).assumingMemoryBound(to: UInt8.self)
        return places.map { place in (0..<3).map { Int(data[Int(place.y) * 800 + Int(place.x) * 4 + $0]) } }
    }

    @Test func wordsBesideALineAreOnTheColorOfTheCanvas() throws {
        var line = Connector(
            start: .init(point: Point(x: 10, y: 60)), end: .init(point: Point(x: 190, y: 60), arrow: true), color: .red)
        (line.label, line.labelBeside) = ("mmmm", true)
        // Between the words and their edge, on the line under them, and beside them.
        let box = line.besideBox(width: 50, height: 17)
        let places = [
            Point(x: box.minX - 1, y: box.midY), Point(x: 100, y: 60), Point(x: 20, y: box.midY),
        ]
        let light = try colors(line, dark: false, at: places)
        let dark = try colors(line, dark: true, at: places)
        #expect(light[0].allSatisfy { $0 > 240 } && dark[0].allSatisfy { $0 < 40 }, "\(light[0]) \(dark[0])")
        #expect(light[1][0] > 200 && light[1][1] < 120, "the line goes on under the words")
        #expect(light[2] == dark[2] && light[2][1] > 150, "nothing else is covered")
    }

    @Test func anSVGHasTheSameArrowsAndWords() async throws {
        let diagram = try #require(
            SequenceDiagram("sequenceDiagram\nA->>B: Hello there\nB--)A: Later\nA-xB: Lost\nB->>B: Think"))
        let url = FileManager.default.temporaryDirectory.appending(path: "\(UUID().uuidString).svg")
        defer { try? FileManager.default.removeItem(at: url) }
        let board = Board(title: "", items: diagram.items(.ocean))
        _ = try await BoardExport(board, images: [:]).svg(to: url, files: [:]) { _ in }
        let text = try String(contentsOf: url, encoding: .utf8)
        for words in ["Hello there", "Later", "Lost", "Think"] { #expect(text.contains(">\(words)<")) }
        // Two lifelines, four arrows, an open head and the two strokes of a cross.
        #expect(text.components(separatedBy: "<polyline").count - 1 == 2 + 4 + 1 + 2)
    }
}
