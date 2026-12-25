import AnyColourCore
import CoreGraphics
import Foundation
import Synchronization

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
/// from the main thread but for the ink. Cancelling the task it runs in, or an error, leaves no file, and what was
/// there before.
public struct BoardExport: Sendable {
    /// With all that is under covers. Only `content` is for a file.
    private let board: Board
    private let source: Artwork.Source
    private let hidesCovered: Bool
    /// Whether the board shows its paper, which only a web page does too.
    let showsPaper: Bool
    /// Ink that cannot be drawn just now is waited for, and without it there is no file. A picture that is only for
    /// the screen does without.
    public var needsAllInk = true

    /// `images` holds the pictures that could be read.
    public init(_ board: Board, images: Artwork = [:]) { self.init(board, images: images, covers: nil) }

    init(_ board: Board, images: Artwork, covers: CoverChoice?) {
        showsPaper = board.showsGrid
        hidesCovered = covers == .covered && board.hasCovers
        var plain = covers == .revealed ? board.withoutCovers : board
        plain.showsGrid = false
        self.board = plain
        source = images.source(for: plain)
    }

    /// What goes into a file.
    struct Content: Sendable {
        var board: Board
        var source: Artwork.Source
        /// Files that are on no disk, by asset name.
        var made: [String: Data] = [:]

        func missing(from artwork: Artwork) -> [ExportNote] {
            let count = board.visibleItems.count { item in
                guard case .picture(let picture) = item.content else { return false }
                if let file = artwork.pdf(picture.asset) { return file.size(ofPage: picture.page ?? 1) == nil }
                return artwork[picture.asset] == nil
            }
            return count == 0 ? [] : [.missingPictures(count)]
        }

        /// The part of the board to export, if it can be drawn at all.
        func area() throws -> Rect {
            guard let area = Exporter.contentRect(board) else { throw Exporter.Failure.nothingToExport }
            return try BoardExport.check(area)
        }
    }

    /// The board without what its covers hide, which may take drawing.
    func content() async throws -> Content {
        let whole = Content(board: board, source: source)
        return hidesCovered ? try await whole.withoutCovered(needsAllInk: needsAllInk) : whole
    }

    /// The files that show, some of which may be sound or video.
    public var fileCards: [FileCard] { (hidesCovered ? board.inTheOpen : board).fileCards }

    /// How much there is to draw, counting each stroke and each cell of a table.
    public var partCount: Int { board.partCount }

    /// Only a damaged file has items so far out that the arithmetic stops working.
    static func check(_ area: Rect) throws -> Rect {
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

    /// One page of the file.
    struct Sheet {
        var size: CGSize
        /// The part of the board to draw, which has to include all that shows.
        var area: Rect
        /// Pixels of ink for each board unit.
        var inkScale: Double
        /// How long a board unit is on the page, which is how long shadows are drawn.
        var unit: Double
        /// Puts the area on the page, in a context whose y axis points down.
        var place: (CGContext) -> Void
    }

    /// One page per scene, or a single page of everything when there are no scenes.
    @concurrent
    public func pdf(to url: URL, progress: @escaping ProgressReport) async throws -> [ExportNote] {
        let content = try await content()
        let pages =
            try content.board.scenes.isEmpty ? [content.area()] : content.board.scenes.map { try Self.check($0.rect) }
        let artwork = Artwork(content.source)
        let scene = BoardRenderer.Scene(board: content.board, index: BoardIndex(content.board.items))
        let sheets = pages.map { page in
            // Text and lines are as sharp however far the page is shrunk.
            let fit = min(1, Self.pageLimit / max(page.width, page.height))
            return Sheet(
                size: CGSize(width: page.width * fit, height: page.height * fit), area: page,
                inkScale: Self.inkScale(Self.inkScale, on: page, of: scene), unit: fit
            ) { context in
                context.scaleBy(x: fit, y: fit)
                context.translateBy(x: -page.x, y: -page.y)
                context.clip(to: page.cgRect)
            }
        }
        let notes = try await write(sheets, to: url, artwork, titles: content.board, progress: progress) { _ in scene }
        let scale = sheets.map(\.inkScale).min() ?? 1
        return content.missing(from: artwork) + (scale < 1 ? [.coarseInk(scale)] : []) + notes
    }

    /// Writes a PDF. `scene` says what is on each sheet, made only when it is needed. `titles` is the board whose
    /// frames have their titles shown.
    func write(
        _ sheets: [Sheet], to url: URL, _ artwork: Artwork, titles: Board?, progress: @escaping ProgressReport,
        scene: (Int) -> BoardRenderer.Scene
    ) async throws -> [ExportNote] {
        guard !sheets.isEmpty else { throw Exporter.Failure.nothingToExport }
        var lost = 0
        try await StagedFile.make(url) { staged in
            let sink = try FileSink(staged)
            guard let consumer = sink.consumer, let context = CGContext(consumer: consumer, mediaBox: nil, nil)
            else { throw Exporter.Failure.cannotWrite }
            let count = Double(sheets.count)
            for (index, sheet) in sheets.enumerated() {
                var renderer = BoardRenderer(images: artwork, scale: sheet.inkScale)
                renderer.outlines = true
                renderer.shadowUnit = CGSize(width: sheet.unit, height: -sheet.unit)
                lost += try await draw(sheet, of: scene(index), with: renderer, titles: titles, in: context) {
                    progress((Double(index) + $0) / count)
                }
                try sink.check()
            }
            context.closePDF()
            try sink.finish()
        }
        return lost > 0 ? [.missingInk] : []
    }

    /// `wanted`, or less where there would be too many pixels of ink.
    static func inkScale(_ wanted: Double, on page: Rect, of scene: BoardRenderer.Scene) -> Double {
        let ink = zip(scene.board.items, scene.index.extents).reduce(0.0) { sum, next in
            guard case .ink = next.0.content, scene.board.isVisible(next.0), next.1.intersects(page) else { return sum }
            let width = min(next.1.maxX, page.maxX) - max(next.1.minX, page.minX)
            let height = min(next.1.maxY, page.maxY) - max(next.1.minY, page.minY)
            return sum + width * height
        }
        return min(wanted, (inkLimit / max(ink, 1)).squareRoot())
    }

    /// Returns how many pictures of ink are missing.
    private func draw(
        _ sheet: Sheet, of scene: BoardRenderer.Scene, with renderer: BoardRenderer, titles: Board?,
        in context: CGContext, progress: @escaping ProgressReport
    ) async throws -> Int {
        let (area, scale) = (sheet.area, sheet.inkScale)
        let grid = PixelGrid(scale: scale, offset: Point(x: area.x * scale, y: area.y * scale))
        // Ending the page is when the ink is written, which takes about as long as drawing it.
        let written = WrittenPictures { progress(0.5 + $0 / 2) }
        let drawing = PatientDrawing(
            renderer: renderer, scene: scene, grid: grid, packsInk: true, needsAllInk: needsAllInk,
            onRead: written.countOne)

        var box = CGRect(x: 0, y: 0, width: max(1, sheet.size.width), height: max(1, sheet.size.height))
        context.beginPage(mediaBox: &box)
        context.translateBy(x: 0, y: box.height)
        context.scaleBy(x: 1, y: -1)
        sheet.place(context)
        let outcome = try await drawing.draw(grid.pixels(touching: area), in: context) { progress($0 / 2) }
        if let titles { renderer.drawTitles(titles, in: context) }
        written.expect(outcome.pictures)
        context.endPage()
        try Task.checkCancellation()
        progress(1)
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

extension FileSink {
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
