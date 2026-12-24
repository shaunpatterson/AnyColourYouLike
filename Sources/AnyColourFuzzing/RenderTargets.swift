import AnyColourCanvas
import AnyColourCore
import CoreGraphics
import Foundation

/// Drawing whatever a file says.
@MainActor
enum RenderTargets {
    static func render(_ choices: Choices, _ folder: URL) async throws {
        let pages = choices.once(in: 4) ? choices.damagedBytes(Pictures.pdf) : Pictures.pdf
        let assets = [PackageFiles.name(of: Pictures.png): Pictures.png, PackageFiles.name(of: pages): pages]
        guard let board = try await FileTargets.opened(choices, folder, assets: assets) else { return }
        var images = Artwork()
        for (name, data) in assets { images.add(data, as: name) }
        choices.note("the screen")
        onScreen(Editor(board: board), images, choices)
        let export = BoardExport(board, images: images)
        let file = folder.appending(path: "export")
        choices.note("PNG")
        try await png(export, board, to: file)
        choices.note("PDF")
        try await pdf(export, board, to: file)
        choices.note("SVG")
        try await svg(export, assets, to: file)
        choices.note("web page")
        try await webPage(BoardExport(board.asItLooks, images: images, covers: .covered), assets, to: file)
        choices.note("Markdown")
        try require(!BoardOutline(board).markdown().isEmpty, "an empty outline")
        choices.note("JSON Canvas")
        do { _ = try JSONCanvas.items(from: JSONCanvas.export(board)) } catch {
            throw Broken("this app cannot read its own JSON Canvas: \(error)")
        }
    }

    private static func onScreen(_ editor: Editor, _ images: Artwork, _ choices: Choices) {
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

    /// Only part of it: the whole is up to 8,192 pixels a side, which takes most of a second to press together.
    private static func png(_ export: BoardExport, _ board: Board, to file: URL) async throws {
        guard let area = Exporter.contentRect(board) else { return }
        let part = Rect(x: area.midX - 200, y: area.midY - 150, width: 400, height: 300)
        do {
            _ = try await export.png(of: part, to: file) { _ in }
            try require(Exporter.decode(Data(contentsOf: file)) != nil, "the PNG cannot be read")
        } catch let failure as Exporter.Failure { try nothing(at: file, after: failure) }
    }

    private static func pdf(_ export: BoardExport, _ board: Board, to file: URL) async throws {
        // Ink on a page this large is drawn in hundreds of sheets, which takes its time but no more memory.
        if let area = Exporter.contentRect(board), area.width * area.height > 1e8 { return }
        do {
            _ = try await export.pdf(to: file) { _ in }
            let document = CGPDFDocument(file as CFURL)
            let pages = max(1, board.scenes.count)
            try require(
                document?.numberOfPages == pages, "the PDF has \(document?.numberOfPages ?? -1) of \(pages) pages")
        } catch let failure as Exporter.Failure { try nothing(at: file, after: failure) }
        do { _ = try await export.annotatedPDF(to: file) { _ in } } catch let failure as Exporter.Failure {
            try nothing(at: file, after: failure)
        }
    }

    private static func svg(_ export: BoardExport, _ files: [String: Data], to file: URL) async throws {
        do {
            _ = try await export.svg(to: file, files: files) { _ in }
            try isXML(Data(contentsOf: file), "the SVG")
            try FileManager.default.removeItem(at: file)
        } catch let failure as Exporter.Failure { try nothing(at: file, after: failure) }
    }

    /// Browsers forgive almost anything, so the drawing in the page is held to what an SVG file is.
    private static func webPage(_ export: BoardExport, _ files: [String: Data], to file: URL) async throws {
        do {
            _ = try await export.webPage(to: file, files: files, clips: [:]) { _ in }
            let page = try Data(contentsOf: file)
            guard let start = page.range(of: Data("<svg ".utf8)), let end = page.range(of: Data("</main>".utf8)) else {
                throw Broken("the web page has no drawing in it")
            }
            try isXML(page[start.lowerBound..<end.lowerBound], "the drawing in the web page")
            let scripts = (String(bytes: page, encoding: .utf8) ?? "").components(separatedBy: "<script").count - 1
            try require(scripts == 1, "the web page has \(scripts) scripts")
            try FileManager.default.removeItem(at: file)
        } catch let failure as Exporter.Failure { try nothing(at: file, after: failure) }
    }

    private static func isXML(_ data: Data, _ name: String) throws {
        let parser = XMLParser(data: data)
        let isWhole = parser.parse()
        let problem = parser.parserError.map(String.init(describing:)) ?? ""
        try require(isWhole, "\(name) is not XML, line \(parser.lineNumber): \(problem)")
    }

    /// Whatever cannot be exported leaves the file that was there as it was.
    private static func nothing(at file: URL, after failure: Exporter.Failure) throws {
        let left = try? FileManager.default.contentsOfDirectory(atPath: file.deletingLastPathComponent().path)
        let parts = (left ?? []).filter { $0.contains("export") && $0 != "export" }
        try require(parts.isEmpty, "\(parts) were left after “\(failure)”")
    }
}
