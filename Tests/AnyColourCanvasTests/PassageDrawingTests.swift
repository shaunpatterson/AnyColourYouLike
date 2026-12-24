import AnyColourCore
import CoreGraphics
import CoreText
import Foundation
import PDFKit
import Testing

@testable import AnyColourCanvas

/// One page with these lines of 30 point type, the first 100 points from the top and 60 apart.
@MainActor
private func article(_ lines: [String], page box: CGRect) throws -> Data {
    let data = NSMutableData()
    var media = box
    let consumer = try #require(CGDataConsumer(data: data))
    let context = try #require(CGContext(consumer: consumer, mediaBox: &media, nil))
    let font = CTFontCreateWithName("Helvetica" as CFString, 30, nil)
    context.beginPDFPage(nil)
    for (i, line) in lines.enumerated() {
        context.textPosition = CGPoint(x: box.minX + 60, y: box.maxY - 100 - 60 * Double(i))
        let words = NSAttributedString(string: line, attributes: [.init(kCTFontAttributeName as String): font])
        CTLineDraw(CTLineCreateWithAttributedString(words), context)
    }
    context.endPDFPage()
    context.closePDF()
    return data as Data
}

private let letter = CGRect(x: 0, y: 0, width: 600, height: 800)

/// A board with one page on it, as an app would have it open.
@MainActor
private struct Desk {
    let controller: CanvasController
    let page: UUID
    let file: PDFFile

    init(_ data: Data, frame: Rect) throws {
        let item = Item(content: .picture(Picture(frame: frame, asset: "a", page: 1)))
        controller = CanvasController(editor: Editor(board: Board(title: "", items: [item])))
        (page, file) = (item.id, try PDFFile(data))
    }

    func begin() -> Bool { controller.beginPickingWords(on: page, file.words(ofPage: 1)) }

    func drag(_ from: Point, _ to: Point) {
        controller.pointerDown(at: from, time: 0)
        controller.pointerMoved(to: to, time: 0.1)
        controller.pointerUp(at: to, time: 0.2)
    }

    func shades(_ items: [Item]) throws -> Shades {
        var images = Artwork()
        images.add(file, as: "a")
        return try screen(items, Rect(x: 0, y: 0, width: 600, height: 800), scale: 1, images: images)
    }
}

@MainActor
struct PassageDrawingTests {
    @Test
    func wordsAreWhereTheyAreDrawnAlsoOnPagesTurnedOrOffCenter() throws {
        let plain = try article(["Over here", "below"], page: CGRect(x: 300, y: -50, width: 600, height: 800))
        for turn in [0, 90, 180, 270] {
            let file = try PDFFile(try changed(plain, options: [:]) { $0.page(at: 0)?.rotation = turn })
            let words = file.words(ofPage: 1).words
            #expect(words.map(\.text) == ["Over", "here", "below"], "\(turn)")
            let shades = try Shades(try #require(file.bitmap(ofPage: 1, longest: 800)))
            var (inside, outside) = (0, 0)
            for y in 0..<shades.height {
                for x in 0..<shades.width where shades[x, y] < 128 {
                    let place = Point(
                        x: (Double(x) + 0.5) / Double(shades.width), y: (Double(y) + 0.5) / Double(shades.height))
                    if words.contains(where: { $0.box.contains(place) }) { inside += 1 } else { outside += 1 }
                }
            }
            #expect(inside > 500 && outside * 50 < inside, "\(turn): \(inside) in the boxes, \(outside) not")
        }
    }

    @Test
    func aPassageIsPickedAndHighlightedOverItsWords() throws {
        let desk = try Desk(
            try article(["The quick brown", "fox jumps"], page: letter),
            frame: Rect(x: 0, y: 0, width: 600, height: 800))
        #expect(desk.begin())
        // From just before "quick" to the end of the second line.
        desk.drag(Point(x: 125, y: 92), Point(x: 500, y: 152))
        #expect(desk.controller.passage?.text == "quick brown fox jumps")
        let before = try desk.shades(desk.controller.editor.board.items)
        desk.controller.highlightPassage()
        let after = try desk.shades(desk.controller.editor.board.items)
        // Between "quick" and "brown", between the lines, and before "quick".
        #expect(before[193, 92] > 250 && after[193, 92] < 245)
        #expect(after[193, 125] > 250 && after[70, 74] > 250)
    }

    @Test
    func cjkIsPickedByTheWordAndScansNotAtAll() throws {
        let words = try PDFFile(try article(["私は東京に行く。"], page: letter)).words(ofPage: 1).words
        #expect(words.count > 2 && words.map(\.text).joined() == "私は東京に行く。")
        #expect(words.dropFirst().allSatisfy(\.isJoined) && words.first?.isJoined == false)

        let scan = try Desk(try article([], page: letter), frame: Rect(x: 0, y: 0, width: 600, height: 800))
        #expect(!scan.begin() && !scan.controller.isPickingWords)
        for page in [0, 2, .max, .min] { #expect(scan.file.words(ofPage: page).words.isEmpty) }
    }

    @Test
    func wordsBesideThePageAreNotOffered() throws {
        let data = try article(["Seen", "Hidden"], page: letter)
        let trimmed = try changed(data, options: [:]) { document in
            document.page(at: 0)?.setBounds(CGRect(x: 0, y: 660, width: 600, height: 140), for: .cropBox)
        }
        #expect(try PDFFile(trimmed).words(ofPage: 1).words.map(\.text) == ["Seen"])
    }
}
