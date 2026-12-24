import AnyColourCanvas
import AnyColourCore
import CoreGraphics
import Foundation

/// Drawing whatever a file says.
@MainActor
enum RenderTargets {
    static func render(_ choices: Choices, _ folder: URL) async throws {
        let picture = Pictures.png
        let name = PackageFiles.name(of: picture)
        guard let board = try await FileTargets.opened(choices, folder, assets: [name: picture]) else { return }
        let images = Exporter.decode(picture).map { [name: $0] } ?? [:]
        choices.note("the screen")
        onScreen(Editor(board: board), images, choices)
        choices.note("PNG")
        try png(board, images)
        choices.note("PDF")
        try pdf(board, images)
        choices.note("SVG")
        try svg(board, [name: picture])
        choices.note("JSON Canvas")
        do { _ = try JSONCanvas.items(from: JSONCanvas.export(board)) } catch {
            throw Broken("this app cannot read its own JSON Canvas: \(error)")
        }
    }

    private static func onScreen(_ editor: Editor, _ images: [String: CGImage], _ choices: Choices) {
        guard
            let context = CGContext(
                data: nil, width: 400, height: 300, bitsPerComponent: 8, bytesPerRow: 0,
                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { return }
        var viewport = Viewport()
        let cache = CanvasCache()
        for step in 0..<2 {
            if let area = Exporter.contentRect(editor.board) { viewport.show(area, viewWidth: 400, viewHeight: 300) }
            var frame = CanvasCache.Frame(
                editor: editor, viewport: viewport, size: CGSize(width: 400, height: 300), pixelScale: 1)
            (frame.images, frame.dark) = (images, step == 1)
            cache.draw(frame, in: context)
            EditingSteps.take(on: editor, choices)
        }
    }

    private static func png(_ board: Board, _ images: [String: CGImage]) throws {
        do {
            let data = try Exporter.png(board, images: images, longestSide: 500)
            try require(Exporter.decode(data) != nil, "the PNG cannot be read")
        } catch let failure as Exporter.Failure { _ = failure }
    }

    private static func pdf(_ board: Board, _ images: [String: CGImage]) throws {
        do {
            let data = try Exporter.pdf(board, images: images)
            let document = CGDataProvider(data: data as CFData).flatMap(CGPDFDocument.init)
            let pages = max(1, board.scenes.count)
            try require(
                document?.numberOfPages == pages, "the PDF has \(document?.numberOfPages ?? -1) of \(pages) pages")
        } catch let failure as Exporter.Failure { _ = failure }
    }

    private static func svg(_ board: Board, _ images: [String: Data]) throws {
        do {
            let parser = XMLParser(data: try SVGExporter.svg(board, images: images))
            let isWhole = parser.parse()
            let problem = parser.parserError.map(String.init(describing:)) ?? ""
            try require(isWhole, "the SVG is not XML, line \(parser.lineNumber): \(problem)")
        } catch let failure as Exporter.Failure { _ = failure }
    }
}
