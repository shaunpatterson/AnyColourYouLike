import AnyColourCore
import CoreGraphics
import Foundation
import PDFKit
import Testing

@testable import AnyColourCanvas

/// A folder that goes away with the test.
final class ExportFolder {
    let url = FileManager.default.temporaryDirectory.appending(path: "export-\(UUID().uuidString)")
    /// Everything in it, hidden files too.
    var names: [String] {
        get throws { try FileManager.default.subpathsOfDirectory(atPath: url.path).sorted() }
    }

    init() throws { try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true) }

    deinit {
        chmod(url.path, 0o755)
        try? FileManager.default.removeItem(at: url)
    }

    func file(_ name: String) -> URL { url.appending(path: name) }
}

enum ExportKind: CaseIterable {
    case pdf, png, svg

    @discardableResult
    func write(_ board: Board, to url: URL) async throws -> [ExportNote] {
        try await write(board, images: [:], to: url) { _ in }
    }

    @discardableResult
    func write(
        _ board: Board, images: [String: CGImage], to url: URL, progress: @escaping ProgressReport
    ) async throws -> [ExportNote] {
        let export = BoardExport(board, images: images)
        return switch self {
        case .pdf: try await export.pdf(to: url, progress: progress)
        case .png: try await export.png(to: url, progress: progress)
        case .svg: try await export.svg(to: url, files: [:], progress: progress)
        }
    }
}

/// A picture to look up points in.
struct Raster {
    static let space = CGColorSpace(name: CGColorSpace.sRGB)
    let width: Int
    let height: Int
    let bytes: [UInt8]

    init(width: Int, height: Int, _ draw: (CGContext) -> Void) throws {
        let colors = try #require(Self.space)
        let context = try #require(CGContext.screenBitmap(width: width, height: height, space: colors))
        context.setFillColor(CGColor(gray: 1, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        draw(context)
        let start = try #require(context.data)
        // Rows can have something after them.
        bytes = (0..<height).flatMap { y in
            UnsafeRawBufferPointer(start: start + y * context.bytesPerRow, count: width * 4)
        }
        (self.width, self.height) = (width, height)
    }

    init(_ image: CGImage) throws {
        try self.init(width: image.width, height: image.height) {
            $0.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        }
    }

    init(png: URL) throws { try self.init(#require(Exporter.decode(Data(contentsOf: png)))) }

    init(page: CGPDFPage, width: Int, height: Int) throws {
        let box = page.getBoxRect(.mediaBox)
        try self.init(width: width, height: height) {
            $0.scaleBy(x: Double(width) / box.width, y: Double(height) / box.height)
            $0.drawPDFPage(page)
        }
    }

    /// Blue, green and red at a place given as a part of the width and the height.
    func color(_ x: Double, _ y: Double) -> [UInt8] {
        let i = (Int(y * Double(height)) * width + Int(x * Double(width))) * 4
        return Array(bytes[i..<(i + 3)])
    }

    func isDark(_ x: Double, _ y: Double) -> Bool { color(x, y).allSatisfy { $0 < 100 } }

    /// How many pixels are nothing like those of the other.
    func clashes(with other: Self) -> Int {
        guard bytes.count == other.bytes.count else { return .max }
        return stride(from: 0, to: bytes.count, by: 4).count { i in
            (i..<(i + 3)).contains { abs(Int(bytes[$0]) - Int(other.bytes[$0])) > 96 }
        }
    }
}

private func page(_ url: URL, _ number: Int = 1) throws -> CGPDFPage {
    try #require(CGPDFDocument(url as CFURL)?.page(at: number))
}

private func block(_ x: Double, _ y: Double, _ side: Double) -> Item {
    Item(
        content: .shape(
            Shape(kind: .rectangle, frame: Rect(x: x, y: y, width: side, height: side), fill: .black, text: "words")))
}

@MainActor
struct BoardExportTests {
    @Test func aBoardMilesAcrossFitsOnAPageAndInAPicture() async throws {
        let folder = try ExportFolder()
        let board = Board(
            title: "wide", items: [block(0, 0, 300_000), block(1_700_000, 700_000, 300_000), ink(scrawl(900_000, 9))])
        let pdf = folder.file("a.pdf")
        #expect(try await ExportKind.pdf.write(board, to: pdf).isEmpty)
        let paper = try page(pdf)
        let size = paper.getBoxRect(.mediaBox).size
        #expect(size.width == 14_400 && size.height < 14_400, "readers refuse longer pages")
        let shown = try Raster(page: paper, width: 200, height: 100)
        #expect(shown.isDark(0.07, 0.1) && shown.isDark(0.93, 0.9) && !shown.isDark(0.5, 0.5))

        let png = folder.file("a.png")
        let notes = try await ExportKind.png.write(board, to: png)
        guard case .reduced(let scale) = notes.first else {
            Issue.record("the person should hear that the picture is smaller")
            return
        }
        let picture = try Raster(png: png)
        #expect(picture.width == 8_192 && abs(Double(picture.width) / scale - 2_000_048) < 300)
        #expect(picture.isDark(0.07, 0.1) && picture.isDark(0.93, 0.9) && !picture.isDark(0.5, 0.5))
    }

    /// Drawn in strips and from sheets, a board looks as it does drawn in one go.
    @Test func piecesAddUpToTheWholePicture() async throws {
        var board = crowded()
        // Further down than one strip of 1024 rows, and ink larger than one sheet of 2048.
        let low = Point(x: 0, y: 500)
        board.items += crowded().items.map { item in
            var copy = Item(content: item.content, meta: item.meta)
            copy.frame = copy.frame.offsetBy(low)
            return copy
        }
        board.items.append(ink(scrawl(20, 480, width: 9, .purple), scrawl(1_300, 700, ink: "marker", width: 20)))
        let folder = try ExportFolder()
        try await ExportKind.png.write(board, to: folder.file("a.png"))
        let pieces = try Raster(png: folder.file("a.png"))
        let whole = try Raster(#require(Exporter.decode(Exporter.png(board))))
        #expect(pieces.width == whole.width && pieces.height > 1_024)
        #expect(difference(pieces.bytes, whole.bytes) == 0)

        // Edges are smoothed differently when a PDF is drawn, but nothing may be missing or in the wrong place.
        try await ExportKind.pdf.write(board, to: folder.file("a.pdf"))
        let printed = try Raster(page: page(folder.file("a.pdf")), width: whole.width, height: whole.height)
        #expect(printed.clashes(with: whole) < whole.width * whole.height / 500)
    }

    @Test func aStrokeAcrossManySheetsHasNoGaps() async throws {
        let points = (0...600).map { i in
            StrokePoint(
                x: Double(i) * 10, y: 100, timeOffset: 0, width: 30, height: 30, opacity: 1, force: 1, azimuth: 0,
                altitude: 1, secondaryScale: 1, threshold: 0)
        }
        let line = Stroke(inkType: "com.apple.ink.pen", color: .black, createdAt: 0, randomSeed: 1, points: points)
        let folder = try ExportFolder()
        try await ExportKind.pdf.write(Board(title: "t", items: [ink(line)]), to: folder.file("a.pdf"))
        let paper = try page(folder.file("a.pdf"))
        let box = paper.getBoxRect(.mediaBox)
        let shown = try Raster(page: paper, width: Int(box.width), height: Int(box.height))
        for x in stride(from: 0.02, to: 0.98, by: 0.001) where !shown.isDark(x, 0.5) {
            Issue.record("a gap at \(x)")
        }
    }

    @Test func wordsInAPDFCanBeCopiedAndAreThereOnce() async throws {
        let folder = try ExportFolder()
        var board = Board(title: "t", items: [block(0, 0, 3_000), ink(scrawl(0, 0))])
        try await ExportKind.pdf.write(board, to: folder.file("a.pdf"))
        #expect(PDFDocument(url: folder.file("a.pdf"))?.string?.components(separatedBy: "words").count == 2)

        board.scenes = (0..<3).map { BoardScene(name: "\($0)", rect: Rect(x: 0, y: 0, width: 400, height: 300)) }
        try await ExportKind.pdf.write(board, to: folder.file("b.pdf"))
        #expect(CGPDFDocument(folder.file("b.pdf") as CFURL)?.numberOfPages == 3)
    }

    @Test func aDamagedPictureCostsThatPictureAndNotTheExport() async throws {
        let red = try Raster.image(CGColor(srgbRed: 1, green: 0, blue: 0, alpha: 1))
        func picture(_ asset: String, _ x: Double) -> Item {
            Item(content: .picture(Picture(frame: Rect(x: x, y: 0, width: 100, height: 100), asset: asset)))
        }
        let board = Board(title: "t", items: [picture("gone", 0), picture("good", 100), picture("gone", 200)])
        let folder = try ExportFolder()
        for kind in [ExportKind.pdf, .png] {
            let file = folder.file("a")
            let seen = try await kind.write(board, images: ["good": red], to: file) { _ in }
            #expect(seen == [.missingPictures(2)])
            let shown =
                kind == .png ? try Raster(png: file) : try Raster(page: page(file), width: 348, height: 148)
            #expect(shown.color(0.5, 0.5)[2] > 240 && shown.color(0.5, 0.5)[0] < 40, "the good one is red")
            #expect(Set(shown.color(0.2, 0.5)).count == 1 && shown.color(0.2, 0.5)[0] < 230, "the other is gray")
        }
        let broken = ["gone": Data("not a picture".utf8), "good": try Data(contentsOf: folder.file("a"))]
        let notes = try await BoardExport(board).svg(to: folder.file("a.svg"), files: broken) { _ in }
        #expect(notes == [.missingPictures(2)])
    }

    @Test(arguments: ExportKind.allCases)
    func cancellingPartWayLeavesNoFile(_ kind: ExportKind) async throws {
        let folder = try ExportFolder()
        let items = (0..<200).map { i in
            i.isMultiple(of: 2) ? block(Double(i) * 30, 0, 20) : ink(scrawl(Double(i) * 30, 40))
        }
        let board = Board(title: "t", items: items)
        await #expect(throws: CancellationError.self) {
            try await kind.write(board, images: [:], to: folder.file("a")) { fraction in
                #expect(fraction < 0.9, "it went on regardless")
                if fraction > 0.3 { withUnsafeCurrentTask { $0?.cancel() } }
            }
        }
        #expect(try folder.names.isEmpty)
    }

    @Test(arguments: ExportKind.allCases)
    func aFolderThatCannotBeWrittenToIsReportedAndKeepsItsFiles(_ kind: ExportKind) async throws {
        let folder = try ExportFolder()
        let board = Board(title: "t", items: [block(0, 0, 100)])
        try Data("old".utf8).write(to: folder.file("a"))
        chmod(folder.url.path, 0o555)
        await #expect(throws: WriteError.notAllowed) { try await kind.write(board, to: folder.file("a")) }
        #expect(try Data(contentsOf: folder.file("a")) == Data("old".utf8))
        #expect(try folder.names == ["a"])
        await #expect(throws: WriteError.unavailable) {
            try await kind.write(board, to: folder.file("no such folder/a"))
        }
    }

    @Test func progressOnlyGoesForwardAndReachesTheEnd() async throws {
        let folder = try ExportFolder()
        var board = Board(title: "t", items: (0..<30).map { ink(scrawl(Double($0) * 200, 0)) })
        board.scenes = [0, 3_000].map { BoardScene(name: "s", rect: Rect(x: $0, y: -50, width: 3_000, height: 200)) }
        for kind in ExportKind.allCases {
            let seen = Fractions()
            try await kind.write(board, images: [:], to: folder.file("a")) { seen.add($0) }
            let all = seen.all
            #expect(all == all.sorted() && all.last == 1 && all.count > 3, "\(kind)")
        }
    }

    @Test func aBoardWithItemsBeyondAllReasonIsRefusedInWords() async throws {
        let folder = try ExportFolder()
        let board = Board(title: "t", items: [block(0, 0, 10), block(1e300, 0, 10)])
        await #expect(throws: Exporter.Failure.tooFarApart) {
            try await ExportKind.pdf.write(board, to: folder.file("a"))
        }
        await #expect(throws: Exporter.Failure.nothingToExport) {
            try await ExportKind.pdf.write(Board(title: "t"), to: folder.file("a"))
        }
    }

    @Test func shadowsFallDownwards() async throws {
        let note = Item(content: .sticky(Sticky(frame: Rect(x: 0, y: 0, width: 100, height: 100), text: "")))
        let folder = try ExportFolder()
        for kind in [ExportKind.pdf, .png] {
            try await kind.write(Board(title: "t", items: [note]), to: folder.file("a"))
            let shown =
                kind == .png
                ? try Raster(png: folder.file("a")) : try Raster(page: page(folder.file("a")), width: 296, height: 296)
            // Two points outside the note, whose margin is 24 of 148.
            let (above, below) = (shown.color(0.5, 22.0 / 148)[0], shown.color(0.5, 126.0 / 148)[0])
            #expect(above > below, "\(kind)")
        }
    }
}

private final class Fractions: @unchecked Sendable {
    private let lock = NSLock()
    private var fractions: [Double] = []
    var all: [Double] { lock.withLock { fractions } }

    func add(_ fraction: Double) { lock.withLock { fractions.append(fraction) } }
}

private extension Raster {
    static func image(_ color: CGColor) throws -> CGImage {
        let colors = try #require(space)
        let context = try #require(CGContext.screenBitmap(width: 20, height: 20, space: colors))
        context.setFillColor(color)
        context.fill(CGRect(x: 0, y: 0, width: 20, height: 20))
        return try #require(context.makeImage())
    }
}
