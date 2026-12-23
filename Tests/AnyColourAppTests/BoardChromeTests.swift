import AnyColourCore
import CoreGraphics
import Foundation
import SwiftUI
import Testing

@testable import AnyColourUI

struct SelectionBarPlacementTests {
    private static let canvas = CGSize(width: 800, height: 600)
    private let bar = CGSize(width: 320, height: 48)

    private func frame(for box: CGRect, handle: Bool = true) throws -> CGRect {
        let grip = handle ? CGPoint(x: box.midX, y: box.minY - 28) : nil
        let centre = try #require(
            SelectionBarPlacement(bar: bar, canvas: Self.canvas).centre(for: box, rotationHandle: grip))
        return CGRect(x: centre.x - bar.width / 2, y: centre.y - bar.height / 2, width: bar.width, height: bar.height)
    }

    /// The middle, each edge, each corner, partly out of sight, and larger than the canvas.
    @Test(arguments: [
        CGRect(x: 350, y: 250, width: 100, height: 100), CGRect(x: 0, y: 250, width: 40, height: 40),
        CGRect(x: 760, y: 250, width: 40, height: 40), CGRect(x: 350, y: 0, width: 100, height: 40),
        CGRect(x: 350, y: 560, width: 100, height: 40), CGRect(x: 0, y: 0, width: 40, height: 40),
        CGRect(x: 760, y: 560, width: 40, height: 40), CGRect(x: 790, y: 590, width: 200, height: 200),
        CGRect(x: -190, y: -190, width: 200, height: 200), CGRect(x: 350, y: 60, width: 100, height: 520),
        CGRect(x: -100, y: -100, width: 1_000, height: 900),
    ])
    func theWholeBarIsOnScreenAndClearOfTheRotationHandle(box: CGRect) throws {
        let placed = try frame(for: box)
        #expect(CGRect(origin: .zero, size: Self.canvas).contains(placed))
        let grip = CGRect(x: box.midX - 14, y: box.minY - 42, width: 28, height: 28)
        #expect(!placed.intersects(grip))
    }

    @Test func itSitsAboveWithRoomAndBelowWithout() throws {
        let middle = CGRect(x: 350, y: 250, width: 100, height: 100)
        #expect(try frame(for: middle).maxY < middle.minY - 28)
        #expect(try frame(for: middle).midX == middle.midX)
        // A line has no handle above it, so the bar comes closer.
        #expect(try frame(for: middle, handle: false).maxY > frame(for: middle).maxY)
        let top = CGRect(x: 350, y: 10, width: 100, height: 100)
        #expect(try frame(for: top).minY > top.maxY)
    }

    @Test func itGoesAwayWithASelectionScrolledOutOfSight() {
        let placement = SelectionBarPlacement(bar: bar, canvas: Self.canvas)
        #expect(placement.centre(for: CGRect(x: 900, y: 0, width: 50, height: 50), rotationHandle: nil) == nil)
        // A level line has no height but is still there.
        #expect(placement.centre(for: CGRect(x: 100, y: 300, width: 90, height: 0), rotationHandle: nil) != nil)
    }
}

struct ToolStripLayoutTests {
    @Test(arguments: ToolStripLayout.allCases)
    func everyToolCanBeReachedAtEveryWidth(layout: ToolStripLayout) {
        #expect(layout.folded.isEmpty || layout.entries.contains(.more))
        #expect(layout.entries.contains(.insert))
        #expect(layout.entries.contains(.stickers) || layout.entries.contains(.more))
    }

    /// Finger-sized buttons, in a landscape iPad, a portrait iPad mini, half a portrait iPad and the narrowest window.
    @Test(arguments: zip(ToolStripLayout.allCases, [1_080.0, 744, 400, 320]))
    func fingerSizedButtonsFit(layout: ToolStripLayout, width: Double) {
        let dividers = layout.entries.count { $0 == .divider }
        let buttons = layout.entries.count - dividers
        let needed =
            Double(buttons) * 44 + Double(dividers) + Double(layout.entries.count - 1) * HitTarget.spacing + 12
        #expect(needed <= width)
    }

    @Test func noTwoToolsShareALetter() {
        #expect(Set(ToolChoice.all.map { String($0.key.character) }).count == ToolChoice.all.count)
    }
}

@MainActor
struct SelectionValuesTests {
    private func note(_ style: TextStyle, color: RGBA = .yellow, opacity: Double? = nil) -> Item {
        Item(
            content: .sticky(Sticky(frame: Rect(x: 0, y: 0, width: 10, height: 10), color: color, textStyle: style)),
            meta: ItemMeta(opacity: opacity))
    }

    private func line(width: Double, arrow: Bool) -> Item {
        var line = Connector(start: .init(point: .zero), end: .init(point: .zero, arrow: arrow), color: .red)
        line.lineWidth = width
        return Item(content: .connector(line))
    }

    @Test func itemsThatAgreeShowTheirValueAndOthersShowMixed() {
        let same = SelectionValues([note(TextStyle(size: 20, bold: true)), note(TextStyle(size: 20))])
        #expect(same.text(\.size) == .one(20))
        #expect(same.text(\.bold) == .mixed && same.text(\.bold).value == nil)
        #expect(same.fill == .one(.yellow) && same.opacity == .one(1))

        let differing = SelectionValues([note(TextStyle(), color: .red), note(TextStyle(), opacity: 0.5)])
        #expect(differing.fill == .mixed && differing.opacity == .mixed)
        #expect(ColorSwatches.name(of: differing.fill) == "Mixed")
    }

    @Test func itemsWithoutASettingDoNotMakeItMixed() {
        let values = SelectionValues([note(TextStyle(size: 30)), line(width: 5, arrow: true)])
        #expect(values.text(\.size) == .one(30))
        #expect(values.line(\.lineWidth) == .one(5) && values.line(\.end.arrow) == .one(true))
        #expect(values.fill == .mixed, "a yellow note and a red line")
        #expect(SelectionValues([line(width: 1, arrow: false)]).text(\.size) == .absent)
    }

    @Test func noOutlineIsAValueOfItsOwn() {
        let frame = Rect(x: 0, y: 0, width: 10, height: 10)
        let bare = Item(content: .shape(Shape(kind: .star, frame: frame)))
        let outlined = Item(content: .shape(Shape(kind: .star, frame: frame, stroke: .red)))
        #expect(ColorSwatches.name(of: SelectionValues([bare]).shape(\.stroke)) == "None")
        #expect(ColorSwatches.name(of: SelectionValues([outlined]).shape(\.stroke)) == "Red")
        #expect(SelectionValues([bare, outlined]).shape(\.stroke) == .mixed)
    }
}
