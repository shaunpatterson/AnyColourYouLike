import AnyColourCore
import CoreGraphics
import Foundation
import ImageIO
import Synchronization
import UniformTypeIdentifiers

/// What somebody should know about a file that came out other than they may expect.
public enum ExportNote: Equatable, Sendable {
    /// Pictures that are damaged or not on this device, left grey.
    case missingPictures(Int)
    /// The whole picture is smaller than the board: this many pixels for each point.
    case reduced(Double)
    /// Ink is less sharp than on the board: this many pixels for each point.
    case coarseInk(Double)
    /// Some ink could not be drawn at all.
    case missingInk
    /// There is no picture of the board at all.
    case notDrawn
}

/// Writes a board to a file other apps can open, whatever its size: piece by piece, straight to the file, and away
/// from the main thread but for the ink. Cancelling the task it runs in, or an error, leaves no file.
public struct BoardExport: Sendable {
    private(set) var board: Board
    let images: [String: CGImage]

    /// `images` holds the pictures that could be read, by asset name.
    public init(_ board: Board, images: [String: CGImage] = [:]) {
        self.board = board
        self.board.showsGrid = false
        self.images = images
    }

    private var missing: [ExportNote] {
        let count = board.visibleItems.count { item in
            guard case .picture(let picture) = item.content else { return false }
            return images[picture.asset] == nil
        }
        return count == 0 ? [] : [.missingPictures(count)]
    }

    /// The part of the board to export, if it can be drawn at all.
    func contentArea() throws -> Rect {
        guard let area = Exporter.contentRect(board) else { throw Exporter.Failure.nothingToExport }
        return try Self.check(area)
    }

    /// Only a damaged file has items so far out that the arithmetic stops working.
    private static func check(_ area: Rect) throws -> Rect {
        let limit = 1e9
        guard area.width > 0, area.height > 0 else { throw Exporter.Failure.nothingToExport }
        guard [area.minX, area.minY, area.maxX, area.maxY].allSatisfy({ abs($0) < limit }) else {
            throw Exporter.Failure.tooFarApart
        }
        return area
    }

    // MARK: PDF

    /// The longest side a PDF page can have, in points: 200 inches.
    private static let pageLimit = 14_400.0
    /// Pixels of ink on one page. Beyond this it gets coarser.
    private static let inkLimit = Double(1 << 30)
    private static let inkScale = 2.0

    /// One page per scene, or a single page of everything when there are no scenes.
    @concurrent
    public func pdf(to url: URL, progress: @escaping ProgressReport) async throws -> [ExportNote] {
        let pages = try board.scenes.isEmpty ? [contentArea()] : board.scenes.map { try Self.check($0.rect) }
        let scene = BoardRenderer.Scene(board: board, index: BoardIndex(board.items))
        let scales = pages.map { inkScale(on: $0, of: scene) }
        var lost = 0
        try await StagedFile.make(url) { staged in
            let sink = try FileSink(staged)
            guard let consumer = sink.consumer, let context = CGContext(consumer: consumer, mediaBox: nil, nil)
            else { throw Exporter.Failure.cannotWrite }
            for (index, page) in pages.enumerated() {
                lost += try await draw(page, of: scene, inkScale: scales[index], in: context) {
                    progress((Double(index) + $0) / Double(pages.count))
                }
                try sink.check()
            }
            context.closePDF()
            try sink.finish()
        }
        let scale = scales.min() ?? Self.inkScale
        return missing + (scale < 1 ? [.coarseInk(scale)] : []) + (lost > 0 ? [.missingInk] : [])
    }

    private func inkScale(on page: Rect, of scene: BoardRenderer.Scene) -> Double {
        let ink = zip(board.items, scene.index.extents).reduce(0.0) { sum, next in
            guard case .ink = next.0.content, board.isVisible(next.0), next.1.intersects(page) else { return sum }
            let cut = (
                width: min(next.1.maxX, page.maxX) - max(next.1.minX, page.minX),
                height: min(next.1.maxY, page.maxY) - max(next.1.minY, page.minY)
            )
            return sum + cut.width * cut.height
        }
        return min(Self.inkScale, (Self.inkLimit / max(ink, 1)).squareRoot())
    }

    /// Returns how many pictures of ink are missing.
    private func draw(
        _ page: Rect, of scene: BoardRenderer.Scene, inkScale: Double, in context: CGContext,
        progress: @escaping ProgressReport
    ) async throws -> Int {
        // Text and lines are as sharp however far the page is shrunk.
        let fit = min(1, Self.pageLimit / max(page.width, page.height))
        var renderer = BoardRenderer(images: images, scale: inkScale)
        renderer.shadowUnit = CGSize(width: fit, height: -fit)
        let grid = PixelGrid(scale: inkScale, offset: Point(x: page.x * inkScale, y: page.y * inkScale))
        // Ending the page is when the ink is written, which takes about as long as drawing it.
        let written = WrittenPictures { progress(0.5 + $0 / 2) }
        let drawing = PatientDrawing(
            renderer: renderer, scene: scene, grid: grid, packsInk: true, onRead: written.countOne)

        var box = CGRect(x: 0, y: 0, width: max(1, page.width * fit), height: max(1, page.height * fit))
        context.beginPage(mediaBox: &box)
        context.translateBy(x: 0, y: box.height)
        context.scaleBy(x: fit, y: -fit)
        context.translateBy(x: -page.x, y: -page.y)
        context.clip(to: page.cgRect)
        let outcome = try await drawing.draw(grid.pixels(touching: page), in: context) { progress($0 / 2) }
        written.expect(outcome.pictures)
        context.endPage()
        try Task.checkCancellation()
        progress(1)
        return outcome.lost
    }

    // MARK: PNG

    /// How many rows of pixels are drawn at a time.
    private static let bandHeight = 1_024

    /// One picture of everything, as sharp as fits in 8192 pixels a side.
    @concurrent
    public func png(to url: URL, progress: @escaping ProgressReport) async throws -> [ExportNote] {
        let area = try contentArea()
        let scale = min(2, Exporter.pixelLimit / max(area.width, area.height))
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
            var renderer = BoardRenderer(images: images, scale: scale)
            renderer.shadowUnit = CGSize(width: scale, height: -scale)
            let drawing = PatientDrawing(
                renderer: renderer, scene: BoardRenderer.Scene(board: board, index: BoardIndex(board.items)),
                grid: PixelGrid(scale: scale, offset: Point(x: area.x * scale, y: area.y * scale)))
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
        return missing + (scale < 1 ? [.reduced(scale)] : []) + (lost > 0 ? [.missingInk] : [])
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
        if let start = context.data {
            sink.write(UnsafeRawBufferPointer(start: start, count: rows.width * 4 * rows.height))
        }
        try sink.check()
        return outcome.lost
    }
}

/// Counts the pictures of ink as Core Graphics writes them at the end of a page.
private final class WrittenPictures: Sendable {
    private let counts = Mutex((done: 0, expected: 0))
    private let progress: ProgressReport

    init(progress: @escaping ProgressReport) { self.progress = progress }

    func expect(_ count: Int) { counts.withLock { $0.expected = count } }

    @Sendable
    func countOne() {
        let (done, expected) = counts.withLock { counts in
            counts.done += 1
            return counts
        }
        if expected > 0 { progress(min(1, Double(done) / Double(expected))) }
    }
}

private extension FileSink {
    /// Lets Core Graphics write to the file.
    var consumer: CGDataConsumer? {
        var callbacks = CGDataConsumerCallbacks(
            putBytes: { info, bytes, count in
                guard let info else { return 0 }
                let sink = Unmanaged<FileSink>.fromOpaque(info).takeUnretainedValue()
                return sink.write(UnsafeRawBufferPointer(start: bytes, count: count)) ? count : 0
            },
            releaseConsumer: { info in
                if let info { Unmanaged<FileSink>.fromOpaque(info).release() }
            })
        return CGDataConsumer(info: Unmanaged.passRetained(self).toOpaque(), cbks: &callbacks)
    }
}
