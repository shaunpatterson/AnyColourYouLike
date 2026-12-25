import AnyColourCore
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

public extension BoardExport {
    /// How many rows of pixels are drawn at a time.
    private static let bandHeight = 1_024

    /// One picture of `part` of the board or of everything, as sharp as fits in 8192 pixels a side, or in fewer.
    @concurrent
    func png(
        of part: Rect? = nil, to url: URL, longestSide: Double? = nil,
        progress: @escaping ProgressReport
    ) async throws -> [ExportNote] {
        let content = try await content()
        let board = content.board
        let area = try part.map(Self.check) ?? content.area()
        let artwork = Artwork(content.source)
        let scale = min(2, (longestSide ?? Exporter.pixelLimit) / max(area.width, area.height))
        let width = max(1, Int((area.width * scale).rounded(.up)))
        let height = max(1, Int((area.height * scale).rounded(.up)))
        var lost = 0
        try await StagedFile.make(url) { staged in
            // The encoder reads the pixels from a file, because all of them at once can be 256 MB.
            let pixels = staged.appendingPathExtension("pixels")
            defer { try? FileManager.default.removeItem(at: pixels) }
            guard let band = Band(width: width, height: min(height, Self.bandHeight)) else {
                throw Exporter.Failure.cannotWrite
            }
            var renderer = BoardRenderer(images: artwork, scale: scale)
            renderer.shadowUnit = CGSize(width: scale, height: -scale)
            let drawing = PatientDrawing(
                renderer: renderer, scene: BoardRenderer.Scene(board: board, index: BoardIndex(board.items)),
                grid: PixelGrid(scale: scale, offset: Point(x: area.x * scale, y: area.y * scale)),
                needsAllInk: needsAllInk)
            let sink = try FileSink(pixels)
            for top in stride(from: 0, to: height, by: Self.bandHeight) {
                let rows = PixelRect(minX: 0, minY: top, maxX: width, maxY: min(height, top + Self.bandHeight))
                lost += try await band.draw(rows, of: drawing, to: sink) {
                    progress((Double(top) + $0 * Double(rows.height)) / Double(height) * 0.8)
                }
            }
            try sink.flush()
            try Self.encode(pixels, width: width, height: height, to: staged)
        }
        progress(1)
        return content.missing(from: artwork) + (scale < 1 ? [.reduced(scale)] : []) + (lost > 0 ? [.missingInk] : [])
    }

    private static func encode(_ pixels: URL, width: Int, height: Int, to url: URL) throws {
        let sink = try FileSink(url)
        let data = try Data(contentsOf: pixels, options: .alwaysMapped)
        guard let provider = CGDataProvider(data: data as CFData), let space = Band.space,
            let image = CGImage(
                width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: width * 4,
                space: space, bitmapInfo: CGBitmapInfo(rawValue: Band.alpha.rawValue), provider: provider, decode: nil,
                shouldInterpolate: false, intent: .defaultIntent),
            let consumer = sink.consumer,
            let destination = CGImageDestinationCreateWithDataConsumer(
                consumer, UTType.png.identifier as CFString, 1, nil)
        else { throw Exporter.Failure.cannotWrite }
        CGImageDestinationAddImage(destination, image, nil)
        let isDone = CGImageDestinationFinalize(destination)
        try sink.finish()
        guard isDone else { throw Exporter.Failure.cannotWrite }
    }
}

/// A strip of a picture, used again for each part of it.
private struct Band {
    static let space = CGColorSpace(name: CGColorSpace.sRGB)
    static let alpha = CGImageAlphaInfo.premultipliedLast

    private let context: CGContext
    private let height: Int

    init?(width: Int, height: Int) {
        guard let colors = Self.space,
            let bitmap = CGContext(
                data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4, space: colors,
                bitmapInfo: Self.alpha.rawValue)
        else { return nil }
        (context, self.height) = (bitmap, height)
    }

    /// Draws some rows and adds them to the file. Returns how many pictures of ink are missing.
    func draw(
        _ rows: PixelRect, of drawing: PatientDrawing, to sink: FileSink, progress: (Double) -> Void
    ) async throws -> Int {
        context.saveGState()
        defer { context.restoreGState() }
        context.clear(CGRect(x: 0, y: 0, width: rows.width, height: height))
        context.translateBy(x: 0, y: Double(height))
        context.scaleBy(x: 1, y: -1)
        context.concatenate(drawing.grid.transform(from: rows))
        let outcome = try await drawing.draw(rows, in: context, progress: progress)
        drawing.renderer.drawTitles(drawing.scene.board, in: context)
        if let start = context.data {
            sink.write(UnsafeRawBufferPointer(start: start, count: rows.width * 4 * rows.height))
        }
        try sink.check()
        return outcome.lost
    }
}
