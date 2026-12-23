import AnyColourCore
import CoreGraphics
import Foundation
import Testing

@testable import AnyColourCanvas

@MainActor
private struct Picture8 {
    let bytes: Data
    let perRow: Int
    let width: Int
    let height: Int

    init(_ png: Data) throws {
        let image = try #require(Exporter.decode(png))
        bytes = try #require(image.dataProvider?.data) as Data
        (perRow, width, height) = (image.bytesPerRow, image.width, image.height)
    }

    /// Red, green, blue of the pixel at a board point exported from `area` at 2x.
    func at(_ x: Double, _ y: Double, in area: Rect) -> [UInt8] {
        let i = Int((y - area.y) * 2) * perRow + Int((x - area.x) * 2) * 4
        return Array(bytes[i..<(i + 3)])
    }
}

private let area = Rect(x: 0, y: 0, width: 200, height: 200)

@MainActor
private func render(_ items: [Item.Content]) throws -> Picture8 {
    try Picture8(Exporter.png(Board(title: "t", items: items.map { Item(content: $0) }), rect: area))
}

@MainActor
private func isDark(_ rgb: [UInt8]) -> Bool { rgb.allSatisfy { $0 < 100 } }
@MainActor
private func isWhite(_ rgb: [UInt8]) -> Bool { rgb.allSatisfy { $0 > 240 } }

@MainActor
@Test(arguments: Shape.Kind.allCases.filter { $0 != .custom })
func everyShapeFillsSomeButNotAllOfItsBox(kind: Shape.Kind) throws {
    let frame = Rect(x: 20, y: 20, width: 160, height: 160)
    let picture = try render([.shape(Shape(kind: kind, frame: frame, fill: .black))])
    var dark = 0
    for y in stride(from: 22.0, to: 178, by: 4) {
        for x in stride(from: 22.0, to: 178, by: 4) where isDark(picture.at(x, y, in: area)) { dark += 1 }
    }
    #expect(dark > 300, "\(kind) drew too little")
    #expect(kind == .rectangle ? dark == 1_521 : dark < 1_521, "\(kind) is just a rectangle")
    #expect(isWhite(picture.at(5, 5, in: area)))
}

@MainActor
@Test func textTablesLinesAndPicturesAreDrawnTheRightWayUp() throws {
    let source = try Exporter.png(
        Board(
            title: "half",
            items: [
                Item(
                    content: .shape(
                        Shape(kind: .rectangle, frame: Rect(x: 0, y: 0, width: 100, height: 40), fill: .black)))
            ]),
        rect: Rect(x: 0, y: 0, width: 100, height: 100))
    let image = try #require(Exporter.decode(source))
    let board = Board(
        title: "t",
        items: [
            Item(
                content: .picture(AnyColourCore.Picture(frame: Rect(x: 0, y: 0, width: 100, height: 100), asset: "a"))),
            Item(content: .text(TextBox(frame: Rect(x: 100, y: 100, width: 100, height: 100), text: "MMMM"))),
            Item(
                content: .connector(
                    Connector(
                        start: .init(point: Point(x: 0, y: 150)), end: .init(point: Point(x: 90, y: 150), arrow: true)))
            ),
        ])
    let picture = try Picture8(Exporter.png(board, rect: area, images: ["a": image]))
    #expect(isDark(picture.at(50, 10, in: area)) && isWhite(picture.at(50, 90, in: area)), "picture flipped")
    let inked = { (rows: Range<Int>) in
        rows.contains { y in (108..<190).contains { x in isDark(picture.at(Double(x), Double(y), in: area)) } }
    }
    #expect(inked(108..<132) && !inked(160..<200), "text should sit at the top of its box")
    #expect(isDark(picture.at(45, 150, in: area)))
    #expect(isDark(picture.at(82, 153, in: area)), "arrow head")
}

@MainActor
@Test func combiningShapesFollowsTheOperation() throws {
    let left = Shape(kind: .rectangle, frame: Rect(x: 20, y: 20, width: 100, height: 100), fill: .black)
    let right = Shape(kind: .rectangle, frame: Rect(x: 70, y: 20, width: 100, height: 100), fill: .black)
    // Sample left only, overlap, right only.
    let expected: [ShapeOperation: [Bool]] = [
        .unite: [true, true, true], .intersect: [false, true, false], .subtract: [true, false, false],
        .exclude: [true, false, true],
    ]
    for (operation, filled) in expected {
        let editor = Editor(
            board: Board(title: "t", items: [Item(content: .shape(left)), Item(content: .shape(right))]))
        editor.selectAll()
        editor.combine(operation)
        #expect(editor.board.items.count == 1)
        let picture = try Picture8(Exporter.png(editor.board, rect: area))
        #expect([40, 95, 150].map { isDark(picture.at($0, 70, in: area)) } == filled, "\(operation)")
    }
}

@MainActor
@Test func inkIsDrawnBetweenTheItemsAroundIt() throws {
    let points = (0...10).map { i in
        StrokePoint(
            x: 20 + Double(i) * 16, y: 100, timeOffset: 0, width: 20, height: 20, opacity: 1, force: 1, azimuth: 0,
            altitude: 1, secondaryScale: 1, threshold: 0)
    }
    let ink = Item.Content.ink([
        Stroke(inkType: "com.apple.ink.pen", color: .black, createdAt: 0, randomSeed: 1, points: points)
    ])
    let under = Item.Content.shape(
        Shape(kind: .rectangle, frame: Rect(x: 40, y: 80, width: 40, height: 40), fill: .red))
    let over = Item.Content.shape(
        Shape(kind: .rectangle, frame: Rect(x: 120, y: 80, width: 40, height: 40), fill: .red))
    let picture = try render([under, ink, over])
    #expect(isDark(picture.at(60, 100, in: area)))
    #expect(!isDark(picture.at(140, 100, in: area)))
}

@MainActor
private func darkness(_ item: Item.Content, background: RGBA = .white) throws -> Int {
    var board = Board(title: "t", items: [Item(content: item)])
    board.background = background
    let picture = try Picture8(Exporter.png(board, rect: area))
    var count = 0
    for y in stride(from: 0.0, to: 199, by: 1) {
        for x in stride(from: 0.0, to: 199, by: 1) where isDark(picture.at(x, y, in: area)) { count += 1 }
    }
    return count
}

@MainActor
private func text(_ style: TextStyle) throws -> Int {
    try darkness(.text(TextBox(frame: area, text: "mmmm mmmm\nmmmm", style: style)))
}

@MainActor
@Test func textStylesChangeWhatIsDrawn() throws {
    let plain = try text(TextStyle(size: 24))
    #expect(try text(TextStyle(size: 24, bold: true)) > plain)
    #expect(try text(TextStyle(size: 24, list: .bullet)) > plain)
    #expect(try text(TextStyle(size: 24, list: .numbered)) > plain)
    #expect(try text(TextStyle(size: 40)) > plain)
    #expect(try text(TextStyle(size: 24, italic: true, alignment: .trailing)) > 0)
}

@MainActor
@Test func stickyLinkAndEditingStatesDraw() throws {
    let link = LinkCard(frame: Rect(x: 0, y: 0, width: 200, height: 80), url: "https://example.com", title: "Example")
    let picture = try render([.link(link)])
    #expect(picture.at(100, 70, in: area)[0] < 250, "card background")
    #expect(try darkness(.sticky(Sticky(frame: area, text: "note", color: .yellow))) > 0)
    // While an item is being edited its text is left to the editor field.
    let item = Item(content: .sticky(Sticky(frame: area, text: "MMMMMM", color: .white)))
    var shown = Board(title: "t", items: [item])
    shown.showsGrid = false
    let context = try #require(
        CGContext(
            data: nil, width: 200, height: 200, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
    BoardRenderer(editing: item.id).draw(shown, visible: area, in: context)
    let bytes = try #require(context.makeImage()?.dataProvider?.data) as Data
    #expect(bytes.allSatisfy { $0 > 180 }, "text should be hidden")
}

@MainActor
@Test func gridDotsContrastWithTheCanvas() throws {
    for background in [RGBA.white, .black] {
        var board = Board(title: "t")
        board.background = background
        let context = try #require(
            CGContext(
                data: nil, width: 100, height: 100, bitsPerComponent: 8, bytesPerRow: 0,
                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        BoardRenderer().draw(board, visible: Rect(x: 0, y: 0, width: 100, height: 100), in: context)
        let bytes = try #require(context.makeImage()?.dataProvider?.data) as Data
        #expect(Set(stride(from: 0, to: bytes.count, by: 4).map { bytes[$0] }).count > 1, "dots on \(background)")
    }
}

@MainActor
@Test func exportingAnEmptyBoardFailsInsteadOfWritingNothing() {
    #expect(throws: Exporter.Failure.nothingToExport) { _ = try Exporter.png(Board(title: "t")) }
    #expect(throws: Exporter.Failure.nothingToExport) { _ = try Exporter.pdf(Board(title: "t")) }
}
