import AnyColourCore
import CoreGraphics
import Foundation
import PDFKit
import Testing

@testable import AnyColourCanvas

private typealias Picture = AnyColourCore.Picture

private let american = Locale(identifier: "en_US")

@MainActor
@Suite
struct ScaleBarTests {
    private func map(
        _ width: Double, _ unit: BoardScale.Unit, bar: PictureScale.Corner? = .bottomLeft,
        frame: Rect = Rect(x: 0, y: 0, width: 400, height: 300)
    ) -> Picture {
        var picture = Picture(frame: frame, asset: "map")
        picture.scale = PictureScale(width: width, height: width * 0.75, unit: unit, bar: bar)
        return picture
    }

    /// A picture so many meters across, and the bar that belongs on it.
    struct Example: Sendable {
        let width: Double
        let unit: BoardScale.Unit
        let words: String
        let meters: Double
    }

    nonisolated private static let bars = [
        Example(width: 4_000, unit: .kilometers, words: "1 km", meters: 1_000),
        Example(width: 4_000, unit: .meters, words: "1,000 m", meters: 1_000),
        Example(width: 30, unit: .feet, words: "20 ft", meters: 6.096),
        Example(width: 100_000, unit: .miles, words: "10 mi", meters: 16_093.44),
        Example(width: 4e7, unit: .kilometers, words: "10,000 km", meters: 1e7),
        Example(width: 0.5, unit: .centimeters, words: "10 cm", meters: 0.1),
        Example(width: 100, unit: .kilometers, words: "0.02 km", meters: 20),
    ]

    @Test(arguments: bars)
    func itIsARoundLengthAndAsLongAsItSays(example: Example) throws {
        let bar = try #require(ScaleBar(map(example.width, example.unit), locale: american))
        #expect(bar.label == example.words)
        let length = bar.line[2].x - bar.line[1].x
        #expect(abs(length / 400 * example.width - example.meters) < 0.01 * example.meters)
        #expect(length <= 120 && length > 40)
    }

    @Test func itGoesByWhatIsShownAndHowItIsStretched() throws {
        var picture = map(4_000, .meters, frame: Rect(x: 0, y: 0, width: 800, height: 100))
        picture.crop = Rect(x: 0.5, y: 0, width: 0.25, height: 1)
        let bar = try #require(ScaleBar(picture, locale: american))
        // 1000 m are 800 points across.
        #expect(bar.label == "200 m" && abs(bar.line[2].x - bar.line[1].x - 160) < 1)
    }

    @Test(arguments: PictureScale.Corner.allCases) func itIsInItsCornerOfThePicture(corner: PictureScale.Corner) throws
    {
        for frame in [Rect(x: 50, y: 70, width: 400, height: 300), Rect(x: 0, y: 0, width: 3_000, height: 2_000)] {
            let ground = try #require(ScaleBar(map(4_000, .meters, bar: corner, frame: frame), locale: .current)).ground
            #expect(frame.minX < ground.minX && ground.maxX < frame.maxX)
            #expect(frame.minY < ground.minY && ground.maxY < frame.maxY)
            #expect((ground.midX < frame.midX) == (corner == .topLeft || corner == .bottomLeft))
            #expect((ground.midY < frame.midY) == (corner == .topLeft || corner == .topRight))
        }
    }

    @Test func thereIsNoneUnlessItIsAskedFor() {
        #expect(ScaleBar(map(4_000, .meters, bar: nil), locale: .current) == nil)
        #expect(ScaleBar(Picture(frame: Rect(x: 0, y: 0, width: 9, height: 9), asset: "a"), locale: .current) == nil)
        #expect(ScaleBar(map(4_000, .meters, frame: Rect(x: 0, y: 0, width: 0, height: 9)), locale: .current) == nil)
    }

    @Test func everyKindOfFileHasIt() async throws {
        let label = try #require(ScaleBar(map(4_000, .kilometers), locale: .current)).label
        let folder = try ExportFolder()
        func write(_ kind: ExportKind, bar: PictureScale.Corner?) async throws -> URL {
            var images = Artwork()
            images["map"] = try Raster.image(CGColor(srgbRed: 0.6, green: 0.8, blue: 0.6, alpha: 1))
            let url = folder.file("\(kind)-\(bar == nil)")
            let board = Board(title: "Trip", items: [Item(content: .picture(map(4_000, .kilometers, bar: bar)))])
            try await kind.write(board, images: images, to: url) { _ in }
            return url
        }
        for kind in [ExportKind.svg, .webPage] {
            #expect(try String(contentsOf: await write(kind, bar: .bottomLeft), encoding: .utf8).contains(">\(label)<"))
            #expect(try !String(contentsOf: await write(kind, bar: nil), encoding: .utf8).contains(">\(label)<"))
        }
        let pdf = try #require(PDFDocument(url: await write(.pdf, bar: .bottomLeft)))
        #expect(pdf.string?.contains(label) == true)
        let with = try Raster(png: try await write(.png, bar: .bottomLeft))
        let without = try Raster(png: try await write(.png, bar: nil))
        #expect(with.clashes(with: without) > 100)
    }

    @Test func aPageOfAPDFKeepsItWhenItIsExportedWithItsNotes() async throws {
        var page = Picture(frame: Rect(x: 0, y: 0, width: 306, height: 396), asset: "plan", page: 1)
        page.scale = PictureScale(width: 12, height: 16, unit: .meters, bar: .topRight)
        let label = try #require(ScaleBar(page, locale: .current)).label
        var images = Artwork()
        images.add(try letterPDF(["Plan"]), as: "plan")
        let export = BoardExport(Board(title: "", items: [Item(content: .picture(page))]), images: images)
        let data = try await written { try await export.annotatedPDF(to: $0) { _ in } }
        let words = try #require(PDFDocument(data: data)?.string)
        #expect(words.contains("Plan") && words.contains(label))
    }

    @Test func aLineOnAMapSaysSoInEveryFileAndOnScreen() async throws {
        var line = Connector(start: .init(point: Point(x: 50, y: 50)), end: .init(point: Point(x: 150, y: 50)))
        line.showsLength = true
        let board = Board(
            title: "", items: [Item(content: .picture(map(4_000, .kilometers))), Item(content: .connector(line))])
        let folder = try ExportFolder()
        try await ExportKind.svg.write(board, to: folder.file("a.svg"))
        #expect(try String(contentsOf: folder.file("a.svg"), encoding: .utf8).contains(">1 km<"))
        try await ExportKind.pdf.write(board, to: folder.file("a.pdf"))
        #expect(PDFDocument(url: folder.file("a.pdf"))?.string?.contains("1 km") == true)
    }

    /// The line stays as it is, but what it says is part of the map, and sticks out of it here.
    @Test func whatALineSaysIsDrawnAgainWhenTheMapChanges() async throws {
        var line = Connector(
            start: .init(point: Point(x: 20, y: 20)), end: .init(point: Point(x: 180, y: 20)), route: .curved)
        (line.showsLength, line.loop) = (true, 60)
        let picture = map(400, .meters, frame: Rect(x: 0, y: 0, width: 200, height: 40))
        let board = Board(title: "", items: [Item(content: .picture(picture)), Item(content: .connector(line))])
        let id = board.items[0].id
        try await Canvas(board).expectNothingStale(after: [
            ("another scale", { $0.editor.setPictureScale(PictureScale(width: 9, height: 9, unit: .feet), of: id) }),
            ("a larger map", { $0.select(0).editor.resize(to: Rect(x: 0, y: 0, width: 260, height: 40)) }),
            ("no scale", { $0.editor.setPictureScale(nil, of: id) }),
        ])
    }
}
