import AnyColourCore
import CoreGraphics
import Foundation
import Testing

@testable import AnyColourCanvas

/// Pages of a PDF on a canvas that keeps what it drew.
@MainActor
struct PDFCacheTests {
    /// Two pages with ink and a shape over them.
    private func canvas() throws -> Canvas {
        let frames = [Rect(x: 20, y: 20, width: 153, height: 198), Rect(x: 200, y: 20, width: 153, height: 198)]
        var items = frames.enumerated().map { i, frame in
            Item(content: .picture(AnyColourCore.Picture(frame: frame, asset: "a", page: i + 1)))
        }
        items += [ink(scrawl(60, 60, .red)), box(140, 120, .green)]
        let canvas = Canvas(Board(title: "t", items: items))
        canvas.frame.images.add(try letterPDF(["Sharp", "Words"]), as: "a")
        return canvas
    }

    /// The frame as its shapes and letters alone would draw it, with nothing kept from before.
    private func outlines(_ canvas: Canvas) throws -> [UInt8] {
        let viewport = canvas.frame.viewport
        return try Canvas.bytes { context in
            context.scaleBy(x: viewport.zoom, y: viewport.zoom)
            context.translateBy(x: -viewport.origin.x, y: -viewport.origin.y)
            var renderer = BoardRenderer(images: canvas.frame.images, scale: viewport.zoom * canvas.frame.pixelScale)
            renderer.outlines = true
            let corner = viewport.toBoard(Point(x: Canvas.size.width, y: Canvas.size.height))
            renderer.draw(canvas.editor.board, visible: Rect(viewport.origin, corner), in: context)
        }
    }

    @Test
    func everyFrameWithPagesLooksAsIfDrawnAfresh() async throws {
        let canvas = try canvas()
        let page = canvas.editor.board.items[0].id
        try await canvas.expectNothingStale(after: [
            ("scroll", { $0.frame.viewport.pan(by: Point(x: -40, y: -25)) }),
            ("scroll far", { $0.frame.viewport.pan(by: Point(x: -260, y: 60)) }),
            ("scroll back", { $0.frame.viewport.pan(by: Point(x: 300, y: -30)) }),
            ("zoom in", { $0.frame.viewport.zoom(by: 2.7, at: Point(x: 90, y: 60)) }),
            ("scroll by an odd number of pixels", { $0.frame.viewport.pan(by: Point(x: -31.5, y: -17.5)) }),
            ("zoom in close", { $0.frame.viewport.zoom(by: 3, at: Point(x: 120, y: 80)) }),
            ("zoom out", { $0.frame.viewport.zoom(by: 0.1, at: Point(x: 100, y: 100)) }),
            ("crop", { $0.editor.crop(page, to: Rect(x: 0, y: 0, width: 0.8, height: 0.6)) }),
            ("turn", { $0.select(0).editor.rotate(by: 0.4) }),
            ("turn back", { $0.editor.undo() }),
            ("mirror", { $0.select(1).editor.flip(.horizontal) }),
            ("move", { $0.select(1).editor.move(by: Point(x: 12.5, y: 30)) }),
            ("write on it", { $0.editor.addStroke(scrawl(70, 120, ink: "marker", width: 9, .blue)) }),
            ("dark mode", { $0.frame.dark = true }),
        ])
    }

    @Test
    func pagesAreAsSharpAsTheirOutlinesOnceAPinchIsOver() throws {
        let canvas = try canvas()
        _ = try canvas.draw()
        // Two pinches in and one part of the way out, each coming to rest where the page can be read.
        for factor in [2.6, 2.1, 0.6] {
            canvas.frame.isZooming = true
            canvas.frame.viewport.zoom(by: factor, at: Point(x: 80, y: 50))
            // Begins on a whole pixel, so that both drawings are of the same thing.
            let scale = canvas.frame.viewport.zoom * canvas.frame.pixelScale
            let origin = canvas.frame.viewport.origin
            canvas.frame.viewport.origin = Point(
                x: (origin.x * scale).rounded() / scale, y: (origin.y * scale).rounded() / scale)
            _ = try canvas.draw()
            canvas.frame.isZooming = false
            let rested = try canvas.draw()
            #expect(try difference(rested, canvas.drawAfresh()) == 0)
            #expect(try difference(rested, outlines(canvas)) == 0, "blurred after \(factor)")
        }
    }

    @Test
    func aPageAppearsWhenItsFileArrives() throws {
        let canvas = try canvas()
        let file = canvas.frame.images
        canvas.frame.images = [:]
        let before = try canvas.draw()
        canvas.frame.images = file
        let after = try canvas.draw()
        #expect(difference(before, after) > 10_000)
        #expect(try difference(after, canvas.drawAfresh()) == 0)
    }
}
