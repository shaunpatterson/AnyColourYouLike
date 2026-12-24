import AnyColourCore
import CoreGraphics
import CoreText
import Foundation
import Testing

@testable import AnyColourCanvas

private let side = 200
private let area = Rect(x: 0, y: 0, width: Double(side), height: Double(side))

/// What drawing came out as, one pixel to the board unit.
private struct Pixels: Equatable {
    private let bytes: [UInt8]

    init(_ draw: (CGContext) throws -> Void) throws {
        let context = try #require(
            CGContext(
                data: nil, width: side, height: side, bitsPerComponent: 8, bytesPerRow: side * 4,
                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.translateBy(x: 0, y: Double(side))
        context.scaleBy(x: 1, y: -1)
        try draw(context)
        bytes = Array(try #require(context.makeImage()?.dataProvider?.data) as Data)
    }

    @MainActor
    init(_ item: Item, dark: Bool = false) throws {
        var board = Board(title: "t", items: [item])
        board.showsGrid = false
        try self.init { BoardRenderer(dark: dark).draw(board, visible: area, in: $0) }
    }

    private func at(_ x: Int, _ y: Int) -> [Int] { bytes[(y * side + x) * 4..<(y * side + x) * 4 + 3].map(Int.init) }

    /// Places whose colour satisfies `matches`.
    func places(where matches: ([Int]) -> Bool) -> [Point] {
        (0..<side * side).filter { matches(at($0 % side, $0 / side)) }
            .map { Point(x: Double($0 % side), y: Double($0 / side)) }
    }

    func differences(from other: Self) -> [Point] {
        (0..<side * side).filter { at($0 % side, $0 / side) != other.at($0 % side, $0 / side) }
            .map { Point(x: Double($0 % side), y: Double($0 / side)) }
    }
}

private func item(_ content: Item.Content, rotation: Double = 0, _ body: (inout RichText) -> Void) -> Item {
    var content = content
    if var rich = content.richText {
        body(&rich)
        content.richText = rich
    }
    return Item(content: content, rotation: rotation)
}

private func text(_ words: String, _ style: TextStyle = TextStyle()) -> Item.Content {
    .text(TextBox(frame: area, text: words, style: style))
}

private func middle(_ points: [Point]) -> Point {
    let sum = points.reduce(Point.zero, +)
    return Point(x: sum.x / Double(points.count), y: sum.y / Double(points.count))
}

private let checked = [
    Item(content: text("one\ntwo\nthree")),
    Item(content: .sticky(Sticky(frame: area, text: "one\ntwo wraps over more than the one line it starts on\nthree"))),
    Item(content: .shape(Shape(kind: .rectangle, frame: area.insetBy(20), fill: .yellow, text: "one\ntwo\nthree"))),
    Item(content: text("one\ntwo\nthree", TextStyle(size: 30, alignment: .trailing)), rotation: 0.4),
    // The last line has nothing on it yet.
    Item(content: text("one\ntwo\n")),
]

@MainActor
@Suite
struct RichTextDrawingTests {
    @Test func aFormattedWordLooksDifferentAndTheOtherLinesDoNot() throws {
        let plain = try Pixels(item(text("first line\nsecond line")) { _ in })
        let changes: [(inout TextStyle) -> Void] = [
            { $0.bold = true }, { $0.italic = true }, { $0.underline = true }, { $0.strikethrough = true },
            { $0.color = .red }, { $0.highlight = .yellow }, { $0.font = "Georgia" },
        ]
        for (index, change) in changes.enumerated() {
            let formatted = try Pixels(item(text("first line\nsecond line")) { $0.restyle(0..<5, change) })
            let places = formatted.differences(from: plain)
            #expect(places.count > 10, "change \(index) shows")
            #expect(places.allSatisfy { $0.y < 32 }, "change \(index) stays on its line")
        }
        // A change to a later word leaves the ones before it where they were.
        let later = try Pixels(item(text("first line\nsecond line")) { $0.restyle(6..<10) { $0.bold = true } })
        #expect(later.differences(from: plain).allSatisfy { $0.x > 38 })
    }

    @Test func plainTextIsDrawnAsCoreTextDrawsItWhole() throws {
        let words = "Plain words that wrap,\n• and a line\n\n👩‍🚀 cafe\u{301}"
        let style = TextStyle(size: 19, italic: true, color: .blue, underline: true)
        let expected = try Pixels { context in
            context.setFillColor(CGColor(gray: 1, alpha: 1))
            context.fill(area.cgRect)
            var font = try #require(CTFontCreateUIFontForLanguage(.system, 19, nil))
            font = CTFontCreateCopyWithSymbolicTraits(font, 19, nil, .traitItalic, .traitItalic) ?? font
            let attributes: [CFString: Any] = [
                kCTFontAttributeName: font, kCTForegroundColorAttributeName: RGBA.blue.cgColor,
                kCTUnderlineStyleAttributeName: CTUnderlineStyle.single.rawValue,
            ]
            let string = try #require(CFAttributedStringCreate(nil, words as CFString, attributes as CFDictionary))
            let setter = CTFramesetterCreateWithAttributedString(string)
            context.translateBy(x: 8, y: 192)
            context.scaleBy(x: 1, y: -1)
            let path = CGPath(rect: CGRect(x: 0, y: 0, width: 184, height: 184), transform: nil)
            CTFrameDraw(CTFramesetterCreateFrame(setter, CFRange(), path, nil), context)
        }
        #expect(try Pixels(Item(content: text(words, style))) == expected)
    }

    @Test func formattingTheItemsStyleAlreadyHasChangesNothing() {
        let content = text("one two three\nfour", TextStyle(size: 22, bold: true))
        let same = item(content) { rich in
            rich.restyle(0..<3) { $0.bold = true }
            rich.setList(.plain, lines: 0...0)
        }
        #expect(same.content == content)
    }

    @Test(arguments: checked.indices)
    func theBoxThatIsTickedIsTheBoxThatIsDrawn(_ index: Int) throws {
        var list = checked[index]
        list.content.richText?.setList(.checklist, lines: 0...2)
        let before = try Pixels(list)
        for line in 0...2 {
            var ticked = list
            ticked.content.richText?.toggleCheck(line: line)
            let box = middle(try Pixels(ticked).differences(from: before))
            #expect(BoardRenderer.checkBox(in: list, at: box, reach: 1) == line)
            // A fingertip covers more than one box; the nearest counts. The words beside a box are not the box.
            #expect(BoardRenderer.checkBox(in: list, at: box, reach: 22) == line)
            let size = list.content.richText?.style.size ?? 0
            let beside = Point(x: 1.4 * size, y: 0).rotated(by: list.rotation, around: .zero)
            #expect(BoardRenderer.checkBox(in: list, at: box + beside, reach: 22) == nil)
        }
        #expect(BoardRenderer.checkBox(in: checked[index], at: area.center, reach: 500) == nil)
    }

    /// A checklist whose line `line` is due.
    private func dated(_ content: Item, line: Int) -> Item {
        var list = content
        list.content.richText?.setList(.checklist, lines: 0...2)
        list.content.richText?.setDue(DueDate(year: 2_001, month: 9, day: 23), line: line)
        return list
    }

    @Test func aDateIsDrawnBesideItsLineAndMovesNothing() throws {
        let list = item(text("one\ntwo\nthree")) { $0.setList(.checklist, lines: 0...2) }
        let plain = try Pixels(list)
        for line in 0...2 {
            let places = try Pixels(dated(list, line: line)).differences(from: plain)
            #expect(places.count > 100)
            // Lines are about 20 high, and the words end before 80.
            let top = 8 + 20 * Double(line)
            #expect(places.allSatisfy { $0.x > 45 && $0.y > top - 3 && $0.y < top + 24 }, "line \(line)")
        }
    }

    @Test(arguments: checked.indices)
    func aDateWithoutRoomBesideTheWordsGoesUnderThem(_ index: Int) throws {
        // The words fill the line.
        var long = checked[index]
        long.content.richText?.setText("one\ntwo with more\nthree")
        long.content.richText?.restyleAll { $0.size = 24 }
        let list = dated(long, line: 1)
        var undated = list
        undated.content.richText?.setDue(nil, line: 1)
        func box(_ line: Int, _ item: Item) throws -> Point {
            try #require(BoardRenderer.place(ofCheckBox: line, in: item)).rotated(
                by: -item.rotation, around: item.frame.center)
        }
        let gap = try box(2, list).y - box(1, list).y
        let before = try box(2, undated).y - box(1, undated).y
        #expect(gap > before + 20, "the next line makes room")
        #expect(try abs(box(1, list).x - box(1, undated).x) < 0.01)
        // The place of a box is where a tap on it counts.
        for line in 0...2 {
            let place = try #require(BoardRenderer.place(ofCheckBox: line, in: list))
            #expect(BoardRenderer.checkBox(in: list, at: place, reach: 1) == line)
        }
        #expect(BoardRenderer.place(ofCheckBox: 3, in: list) == nil)
    }

    @Test func aLineWithNothingOnItYetCanHaveADate() throws {
        let empty = item(text("\n\n")) { $0.setList(.checklist, lines: 0...2) }
        for line in 0...2 {
            let places = try Pixels(dated(empty, line: line)).differences(from: Pixels(empty))
            #expect(places.count > 100 && places.allSatisfy { $0.x > 28 }, "the date is not on the box")
        }
    }

    @Test func darkModeTurnsWordsLightExceptOnAHighlight() throws {
        let content = item(text("MMMM\nMMMM")) { $0.restyle(0..<4) { $0.highlight = .yellow } }
        let dark = try Pixels(content, dark: true)
        let yellow = dark.places { $0[0] > 230 && $0[2] < 130 }
        let black = dark.places { $0.allSatisfy { $0 < 16 } }
        #expect(!yellow.isEmpty && !black.isEmpty && black.allSatisfy { $0.y < 32 })
        #expect(dark.places { $0.allSatisfy { $0 > 200 } }.allSatisfy { $0.y > 24 })
        // On a note nothing changes, because the note does not.
        let note = item(.sticky(Sticky(frame: area, text: "MMMM"))) { $0.restyle(0..<2) { $0.bold = true } }
        let (light, night) = (try Pixels(note), try Pixels(note, dark: true))
        #expect(light.differences(from: night).allSatisfy { $0.x == 0 || $0.y == 0 || $0.x > 198 || $0.y > 198 })
    }

    @Test func strangersFormattingCanBeDrawn() async throws {
        var wild = TextFormat(link: "x")
        (wild.size, wild.font) = (1e9, "No Such Font")
        let runs = [TextRun(start: 1, length: .max, format: wild), TextRun(start: -3, length: 4, format: wild)]
        let lines = [TextLine](repeating: TextLine(list: .numbered, indent: 99), count: 9)
        for words in ["", "\n", "a👍🏿b\r\nc", "مرحبا\n"] {
            let rich = RichText(words, formatting: TextFormatting(runs: runs, lines: lines))
            var content = text("")
            content.richText = rich
            _ = try Pixels(Item(content: content))
            _ = try await svgData(Board(title: "t", items: [Item(content: content)]), images: [:])
        }
    }
}
