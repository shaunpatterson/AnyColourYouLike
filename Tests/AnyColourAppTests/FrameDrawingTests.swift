import AnyColourCanvas
import AnyColourCore
import CoreGraphics
import Foundation
import Testing

@testable import AnyColourUI

/// A view that keeps what it has drawn must show frames and their titles just as a new one would.
@MainActor
struct FrameDrawingTests {
    private static let size = CGSize(width: 320, height: 240)

    private let controller = CanvasController(editor: Editor(board: Board(title: "t")))
    private let painter = CanvasPainter()
    private let outer: UUID
    private let inner: UUID

    init() {
        controller.viewport = Viewport(origin: Point(x: -20, y: -40), zoom: 0.8)
        let editor = controller.editor
        outer = editor.addFrame(Rect(x: 0, y: 0, width: 300, height: 200))
        inner = editor.addFrame(Rect(x: 30, y: 50, width: 120, height: 100))
        editor.insert(.sticky(Sticky(frame: Rect(x: 50, y: 70, width: 50, height: 50), text: "one", color: .red)))
        editor.selection = []
    }

    private func draw(with painter: CanvasPainter, dark: Bool) throws -> [UInt8] {
        let (width, height) = (Int(Self.size.width) * 2, Int(Self.size.height) * 2)
        let space = try #require(CGColorSpace(name: CGColorSpace.sRGB))
        let context = try #require(
            CGContext(
                data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                space: space,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.translateBy(x: 0, y: Double(height))
        context.scaleBy(x: 2, y: -2)
        painter.paint(controller, images: [:], size: Self.size, pixelScale: 2, dark: dark, in: context)
        let start = try #require(context.data)
        return Array(UnsafeRawBufferPointer(start: start, count: width * 4 * height))
    }

    /// Pixels that differ to the eye.
    private func difference(_ a: [UInt8], _ b: [UInt8]) -> Int {
        if a == b { return 0 }
        return stride(from: 0, to: a.count, by: 4).count { i in
            (i..<(i + 3)).contains { abs(Int(a[$0]) - Int(b[$0])) > 8 }
        }
    }

    /// Does something with one item selected.
    private func with(_ id: UUID, _ act: @escaping (Editor) -> Void) -> () -> Void {
        { [controller] in
            controller.editor.selection = [id]
            act(controller.editor)
        }
    }

    /// Brings the edge of the canvas to the middle of a title, by whole pixels, as the canvas itself scrolls.
    private func scrollThroughTitle() {
        let title = FrameTitle.box(of: controller.frames[0], unit: controller.unit)
        let middle = controller.viewport.toView(Point(x: title.x + 5, y: title.midY))
        controller.viewport.pan(by: Point(x: -middle.x.rounded(), y: -middle.y.rounded()))
    }

    private var steps: [(name: String, act: () -> Void)] {
        let (view, editor) = (controller, controller.editor)
        return [
            ("move", with(outer) { $0.move(by: Point(x: 20, y: 25)) }),
            ("rename", with(outer) { [outer] in $0.setText("Kick-off", of: outer) }),
            ("a title cut short", with(inner) { [inner] in $0.setText("Much too long for its frame", of: inner) }),
            ("resize", with(inner) { $0.resize(to: Rect(x: 60, y: 90, width: 170, height: 80)) }),
            ("zoom in", { view.viewport.zoom(by: 1.7, at: Point(x: 90, y: 60)) }),
            ("zoom out", { view.viewport.zoom(by: 0.3, at: Point(x: 90, y: 60)) }),
            ("rename at the new zoom", with(outer) { [outer] in $0.setText("Later", of: outer) }),
            ("zoom back", { view.viewport.zoom(by: 2, at: Point(x: 20, y: 60)) }),
            ("take the inner one out", with(inner) { $0.move(by: Point(x: 0, y: 260)) }),
            ("and in", with(inner) { $0.move(by: Point(x: 0, y: -265)) }),
            ("scroll the title half off", scrollThroughTitle),
            ("type a title", { [outer] in view.editingItem = outer }),
            ("stop typing", { view.editingItem = nil }),
            ("a dark board", { editor.setBackground(.black) }),
            ("delete", with(outer) { $0.delete() }),
            ("undo", { editor.undo() }),
        ]
    }

    @Test func titlesAndEdgesNeverGoStale() async throws {
        var last = try draw(with: painter, dark: false)
        for (name, act) in steps {
            await Task.yield()
            act()
            let next = try draw(with: painter, dark: false)
            #expect(difference(next, last) > 0, "\(name) should show")
            #expect(try difference(next, draw(with: CanvasPainter(), dark: false)) == 0, "\(name) left something stale")
            last = next
        }
    }

    @Test func aTitleIsSharpInDarkModeAndWhileZooming() throws {
        controller.editor.setShowsGrid(false)
        let light = try draw(with: painter, dark: false)
        let dark = try draw(with: painter, dark: true)
        #expect(try difference(dark, draw(with: CanvasPainter(), dark: true)) == 0)
        #expect(difference(light, dark) > 50_000)

        // The board is stretched meanwhile; the titles are not, and stay with their frames.
        painter.isZooming = true
        controller.viewport.zoom(by: 1.2, at: .zero)
        // Where the title's letters are, light on the dark board.
        func letters(_ bytes: [UInt8]) -> [Bool] {
            let box = FrameTitle.box(of: controller.frames[0], unit: controller.unit)
            let corner = controller.viewport.toView(Point(x: box.x, y: box.y))
            return (0..<40).flatMap { line in
                let start = (Int(corner.y * 2) + line) * Int(Self.size.width) * 2 + Int(corner.x * 2)
                return (start..<(start + 60)).map { bytes[$0 * 4] > 128 }
            }
        }
        let stretched = try letters(draw(with: painter, dark: true))
        #expect(stretched.contains(true))
        #expect(try stretched == letters(draw(with: CanvasPainter(), dark: true)))
    }
}
