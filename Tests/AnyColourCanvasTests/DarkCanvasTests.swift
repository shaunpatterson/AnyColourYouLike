import AnyColourCore
import CoreGraphics
import Foundation
import Testing

@testable import AnyColourCanvas

private let area = Rect(x: 0, y: 0, width: 100, height: 100)

/// Grey level of one pixel of the board as drawn on screen.
@MainActor
private func level(_ items: [Item], at x: Int, _ y: Int, dark: Bool, rotation: Double = 0) throws -> Int {
    var board = Board(title: "t", items: items)
    board.showsGrid = false
    if rotation != 0 { board.items[0].rotation = rotation }
    let context = try #require(
        CGContext(
            data: nil, width: 100, height: 100, bitsPerComponent: 8, bytesPerRow: 400,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
    context.translateBy(x: 0, y: 100)
    context.scaleBy(x: 1, y: -1)
    BoardRenderer(dark: dark).draw(board, visible: area, in: context)
    let bytes = try #require(context.makeImage()?.dataProvider?.data) as Data
    return Int(bytes[y * 400 + x * 4])
}

@MainActor
private func inkLine() -> Item {
    let points = [10.0, 50, 90].map { x in
        StrokePoint(
            x: x, y: 50, timeOffset: 0, width: 16, height: 16, opacity: 1, force: 1, azimuth: 0, altitude: 1,
            secondaryScale: 1, threshold: 0)
    }
    let stroke = Stroke(inkType: "com.apple.ink.pen", color: .black, createdAt: 0, randomSeed: 1, points: points)
    return Item(content: .ink([stroke]))
}

@MainActor
@Test func darkModeSwapsBlackInkAndCanvasButLeavesNotesAlone() throws {
    #expect(try level([inkLine()], at: 50, 50, dark: false) < 40)
    #expect(try level([inkLine()], at: 50, 10, dark: false) > 240)
    #expect(try level([inkLine()], at: 50, 50, dark: true) > 215)
    #expect(try level([inkLine()], at: 50, 10, dark: true) < 45)
    let note = Item(content: .sticky(Sticky(frame: area, color: .white)))
    #expect(try level([note], at: 50, 50, dark: true) > 240)
}

@MainActor
@Test func rotatedShapesAreDrawnRotated() throws {
    let bar = Item(
        content: .shape(Shape(kind: .rectangle, frame: Rect(x: 10, y: 40, width: 80, height: 20), fill: .black)))
    #expect(try level([bar], at: 50, 20, dark: false) > 240)
    #expect(try level([bar], at: 50, 20, dark: false, rotation: .pi / 2) < 40)
    #expect(try level([bar], at: 20, 50, dark: false, rotation: .pi / 2) > 240)
}

@MainActor
private func brightest(_ item: Item, dark: Bool) throws -> Int {
    try stride(from: 0, to: 100, by: 1).flatMap { x in
        try stride(from: 2, to: 100, by: 2).map { y in try level([item], at: x, y, dark: dark) }
    }
    .max() ?? 0
}

@MainActor
@Test(
    arguments: [
        Item.Content.connector(Connector(start: .init(point: .zero), end: .init(point: Point(x: 90, y: 90)))),
        .text(TextBox(frame: area, text: "MMM", style: TextStyle(size: 30))),
        .shape(Shape(kind: .ellipse, frame: area, fill: nil, stroke: .black, lineWidth: 6)),
    ])
func blackMarksOnTheCanvasTurnLightInDarkMode(content: Item.Content) throws {
    #expect(try brightest(Item(content: content), dark: true) > 190, "drawn light on a dark canvas")
}
