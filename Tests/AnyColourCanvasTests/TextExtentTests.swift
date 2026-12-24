import CoreGraphics
import CoreText
import Foundation
import Testing

@testable import AnyColourCanvas
@testable import AnyColourCore

/// Text too tall for its box is drawn past the end of it. If the room it takes were guessed too small, moving
/// something across it would leave a piece missing.
struct TextExtentTests {
    private static let texts = [
        "one", "A sticky note with a few ordinary words on it", "WWWWWWWWWW MMMMMMMMMM @@@@@@@@ %%%%%%%%%",
        "Donaudampfschifffahrtsgesellschaftskapitän", "one\ntwo\n\nthree\n", "漢字かな交じり文は折り返しが違う",
        "👩‍👩‍👧‍👦🎉🎉🎉 emoji", "ภาษาไทยไม่มีช่องว่าง", "a b c d e f g h i j k l m n o p q r s t u v w x y z",
        String(repeating: "w ", count: 5_000), String(repeating: "漢字", count: 5_000),
        // Two accents on each letter, written after it.
        String(repeating: "e\u{302}\u{301}", count: 1_400),
    ]

    private static let styles = [
        TextStyle(), TextStyle(size: 40, bold: true), TextStyle(size: 9, italic: true),
        TextStyle(size: 24, list: .bullet), TextStyle(size: 24, list: .numbered),
        TextStyle(size: 30, font: "Courier New"),
        TextStyle(size: 30, font: "Zapfino"),
    ]

    @Test(arguments: texts)
    func theRoomAllowedForTextIsNeverTooSmall(text: String) {
        for style in Self.styles {
            for width in [40.0, 90, 160, 500] {
                let setter = CTFramesetterCreateWithAttributedString(BoardRenderer.attributed(text, style))
                let size = CGSize(width: width - 16, height: .greatestFiniteMagnitude)
                let height = CTFramesetterSuggestFrameSizeWithConstraints(setter, CFRange(), nil, size, nil).height
                let box = Rect(x: 0, y: 0, width: width, height: 20)
                let room = TextRoom(text, style)
                #expect(room.spill(from: box, centred: false).maxY >= 8 + height, "\(style) in \(width)")
                let centred = room.spill(from: box, centred: true)
                #expect(centred.minY <= 10 - height / 2 && centred.maxY >= 10 + height / 2, "\(style) in \(width)")
            }
        }
    }

    @Test(arguments: texts)
    func theRoomAllowedForFormattedTextIsNeverTooSmall(text: String) {
        for style in Self.styles {
            var rich = RichText(text, style: style)
            rich.restyle(0..<rich.length / 2) { $0.size *= 1.8 }
            rich.restyle(rich.length / 2..<rich.length) { $0.highlight = .yellow }
            for list in TextLine.List.allCases {
                rich.setList(list, lines: 0...0)
                rich.indent(by: 1, lines: 0...0)
                expectRoom(for: rich)
                rich.setDue(DueDate(year: 2_001, month: 12, day: 24, minute: 1_320), line: 0)
                expectRoom(for: rich)
            }
        }
    }

    /// Core Text takes four times as long over a paragraph of twice the length: a page pasted without a break in it
    /// held up everything for seconds.
    @Test(arguments: [("ordinary words ", 0), ("漢字", 24)])
    func anEndlessParagraphIsDrawnInPieces(unit: String, breaks: Int) {
        let text = String(repeating: unit, count: 100_000 / unit.utf16.count)
        let drawn = BoardRenderer.attributed(text, TextStyle()).string
        #expect(drawn.split(separator: "\n").allSatisfy { $0.utf16.count <= TextRoom.longestParagraph })
        #expect(drawn.filter { !$0.isWhitespace } == text.filter { !$0.isWhitespace })
        #expect(drawn.utf16.count - text.utf16.count == breaks)
        // Formatting counts letters from the start, so there nothing may move.
        #expect(BoardRenderer.broken(text, splitting: false).utf16.count == text.utf16.count)
    }

    @Test func anEmptyChecklistLineHasRoomForItsBox() {
        var rich = RichText("", style: TextStyle(size: 60))
        rich.setList(.checklist, lines: 0...0)
        expectRoom(for: rich)
    }

    private func expectRoom(for rich: RichText) {
        for width in [60.0, 160, 500] {
            let box = Rect(x: 0, y: 0, width: width, height: 20)
            for centred in [false, true] {
                var content = Item.Content.text(TextBox(frame: box))
                if centred { content = .shape(Shape(kind: .rectangle, frame: box)) }
                content.richText = rich
                let area = TextRoom(content).spill(from: box, centred: centred)
                guard let layout = TextLayout(rich, in: box, centred: centred) else { continue }
                for line in layout.lines {
                    var (ascent, descent) = (CGFloat.zero, CGFloat.zero)
                    CTLineGetTypographicBounds(line.line, &ascent, &descent, nil)
                    let isInside = line.origin.y - ascent >= area.minY && line.origin.y + descent <= area.maxY
                    #expect(isInside, "\(rich) in \(width)")
                }
                for (mark, start) in layout.dues {
                    let pill = mark.box(at: start)
                    #expect(
                        area.minY <= pill.minY && area.maxY >= pill.maxY && area.maxX >= pill.maxX,
                        "\(rich) in \(width)")
                }
                for (marker, start) in layout.markers where marker.isBox {
                    #expect(area.contains(Point(x: start.x, y: marker.box(at: start).maxY)))
                }
            }
        }
    }

    @Test func aNoteItsTextFitsInIsNotTakenToBeMuchBigger() {
        let room = TextRoom("Item 120: remember to ask about this", TextStyle())
        #expect(room.spill(from: Rect(x: 0, y: 0, width: 160, height: 120), centred: false).height < 200)
    }
}
