#if canImport(AppKit)
    import AnyColourCore
    import AppKit
    import SwiftUI
    import Testing

    @testable import AnyColourUI

    /// A board on the presenter's screen and an audience in front of another.
    @MainActor
    final class Classroom {
        static let box = Rect(x: 300, y: 160, width: 40, height: 40)

        let model: AppModel
        let keys: MemoryKeys
        private let root = temporaryRoot()
        private let screen: NSWindow

        var controller: CanvasController {
            get throws { try #require(model.controller) }
        }
        var editor: Editor {
            get throws { try controller.editor }
        }

        /// A red box in the middle of the presenter's view.
        init() async throws {
            model = try AppModel(root: root)
            keys = model.useMemoryKeys()
            screen = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 320, height: 180), styleMask: [.borderless], backing: .buffered,
                defer: false)
            screen.isReleasedWhenClosed = false
            screen.appearance = NSAppearance(named: .aqua)
            model.viewSize = CGSize(width: 640, height: 360)
            await model.newBoard()
            try controller.viewport = Viewport()
            try editor.setShowsGrid(false)
            try paint(Self.box, .red)
            screen.contentView = NSHostingView(rootView: AudienceView(model: model))
            screen.orderFront(nil)
            try await eventually("the audience has a screen") {
                model.audience.drawing.map { $0.bounds.width > 0 } == true
            }
        }

        @discardableResult
        func paint(_ frame: Rect, _ color: RGBA) throws -> UUID {
            try editor.insert(.shape(Shape(kind: .rectangle, frame: frame, fill: color, stroke: nil)))
        }

        /// A thick red line.
        func write(from start: Point, to end: Point) throws {
            let points = (0...20).map { step in
                let part = Double(step) / 20
                return StrokePoint(
                    x: start.x + (end.x - start.x) * part, y: start.y + (end.y - start.y) * part, timeOffset: part,
                    width: 20, height: 20, opacity: 1, force: 1, azimuth: 0, altitude: 1, secondaryScale: 1,
                    threshold: 0)
            }
            try editor.addStroke(
                Stroke(inkType: "com.apple.ink.pen", color: .red, createdAt: 0, randomSeed: 1, points: points))
        }

        /// What people see, as four numbers a pixel.
        func picture() throws -> NSBitmapImageRep {
            let view = try #require(screen.contentView)
            let bitmap = try #require(view.bitmapImageRepForCachingDisplay(in: view.bounds))
            view.cacheDisplay(in: view.bounds, to: bitmap)
            return bitmap
        }

        func color(_ x: Double, _ y: Double) throws -> NSColor {
            let bitmap = try picture()
            let scale = Double(bitmap.pixelsWide) / screen.frame.width
            return try #require(bitmap.colorAt(x: Int(x * scale), y: Int(y * scale))?.usingColorSpace(.sRGB))
        }

        func isRed(_ x: Double, _ y: Double) throws -> Bool {
            let color = try color(x, y)
            return color.redComponent > 0.8 && color.greenComponent < 0.5
        }

        func isDark() throws -> Bool { try color(160, 90).brightnessComponent < 0.05 }

        func resize(_ width: Double, _ height: Double) {
            screen.setContentSize(NSSize(width: width, height: height))
            screen.layoutIfNeeded()
        }

        func close() async {
            await model.close()
            screen.close()
            try? FileManager.default.removeItem(at: root)
        }
    }

    extension NSBitmapImageRep {
        /// The largest difference in any part of any pixel.
        func difference(from other: NSBitmapImageRep) throws -> Int {
            let (mine, others) = (try #require(bitmapData), try #require(other.bitmapData))
            try #require(bytesPerRow == other.bytesPerRow && pixelsHigh == other.pixelsHigh)
            return (0..<bytesPerRow * pixelsHigh).reduce(0) { max($0, abs(Int(mine[$1]) - Int(others[$1]))) }
        }
    }
#endif
