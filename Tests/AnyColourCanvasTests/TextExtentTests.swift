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

    @Test func aNoteItsTextFitsInIsNotTakenToBeMuchBigger() {
        let room = TextRoom("Item 120: remember to ask about this", TextStyle())
        #expect(room.spill(from: Rect(x: 0, y: 0, width: 160, height: 120), centred: false).height < 200)
    }
}
