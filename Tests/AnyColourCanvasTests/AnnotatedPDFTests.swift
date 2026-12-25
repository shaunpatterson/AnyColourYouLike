import AnyColourCore
import CoreGraphics
import Foundation
import PDFKit
import Testing

@testable import AnyColourCanvas

private typealias Picture = AnyColourCore.Picture

private let frame = Rect(x: 1_000, y: 500, width: 306, height: 396)

private func ink(from a: Point, to b: Point) -> Item {
    let points = [a, b].map {
        StrokePoint(
            x: $0.x, y: $0.y, timeOffset: 0, width: 12, height: 12, opacity: 1, force: 1, azimuth: 0, altitude: 1,
            secondaryScale: 1, threshold: 0)
    }
    return Item(
        content: .ink([Stroke(inkType: "com.apple.ink.pen", color: .black, createdAt: 0, randomSeed: 1, points: points)]
        ))
}

@MainActor
private struct Exported {
    let document: PDFDocument

    init(_ data: Data) throws { document = try #require(PDFDocument(data: data)) }

    func text(_ page: Int) -> String { document.page(at: page)?.string ?? "" }

    func shades(_ page: Int) throws -> Shades {
        let file = try PDFFile(try #require(document.dataRepresentation()))
        return try Shades(try #require(file.bitmap(ofPage: page + 1, longest: 792)))
    }
}

@MainActor
@Suite
struct AnnotatedPDFTests {
    private func annotated(_ board: Board, _ images: Artwork, chosen: Set<UUID>? = nil) async throws -> Exported {
        let export = BoardExport(board, images: images)
        return try Exported(try await written { try await export.annotatedPDF(to: $0, pages: chosen) { _ in } })
    }

    private func artwork(_ files: [String: Data]) -> Artwork {
        var artwork = Artwork()
        for (name, data) in files { artwork.add(data, as: name) }
        return artwork
    }

    @Test
    func theOriginalWordsStaySelectableUnderTheInk() async throws {
        let images = artwork(["a": try letterPDF(["Original"])])
        let note = Item(content: .text(TextBox(frame: Rect(x: 1_020, y: 700, width: 250, height: 40), text: "Remark")))
        let away = Item(content: .text(TextBox(frame: Rect(x: 0, y: 0, width: 250, height: 40), text: "Elsewhere")))
        let behind = Item(content: .text(TextBox(frame: Rect(x: 1_020, y: 600, width: 250, height: 40), text: "Under")))
        let stroke = ink(from: Point(x: 1_020, y: 698), to: Point(x: 1_286, y: 698))
        let page = Item(content: .picture(Picture(frame: frame, asset: "a", page: 1)))
        let board = Board(title: "t", items: [behind, page, note, away, stroke])
        let made = try await annotated(board, images)
        #expect(made.document.pageCount == 1)
        #expect(made.document.page(at: 0)?.bounds(for: .mediaBox).size == CGSize(width: 612, height: 792))
        let found = try #require(made.document.findString("Original", withOptions: []).first)
        // Where it was on the page, to the point.
        let place = found.bounds(for: try #require(found.pages.first))
        #expect(abs(place.minX - 200) < 3 && (685...695).contains(place.minY))
        #expect(made.text(0).contains("Remark"))
        #expect(!made.text(0).contains("Elsewhere") && !made.text(0).contains("Under"))
        let shades = try made.shades(0)
        #expect(shades.at(0.5, 0.5) < 60, "the ink crosses the middle of the page")
        #expect(shades.at(0.5, 0.4) > 245 && shades.at(0.08, 0.94) < 10)
    }

    @Test
    func pagesComeOutInOrderAndUpright() async throws {
        let images = artwork(["a": try letterPDF(["One", "Two", "Three"]), "b": try letterPDF(["Other"])])
        func page(_ asset: String, _ number: Int, x: Double, rotation: Double = 0) -> Item {
            Item(
                content: .picture(
                    Picture(frame: Rect(x: x, y: 0, width: 306, height: 396), asset: asset, page: number)),
                rotation: rotation)
        }
        let layer = Layer(name: "l", hidden: true)
        var hidden = page("a", 2, x: 0)
        hidden.meta.layer = layer.id
        let turned = page("a", 1, x: 1_500, rotation: .pi / 2)
        let other = page("b", 1, x: 500)
        // Along the left edge of the page as it is read, which the turn has put at the top.
        let mark = ink(from: Point(x: 1_653, y: 60), to: Point(x: 1_653, y: 61))
        let board = Board(title: "t", items: [hidden, page("a", 3, x: 1_000), other, turned, mark], layers: [layer])
        let made = try await annotated(board, images)
        #expect(
            (0..<made.document.pageCount).map { made.text($0).trimmingCharacters(in: .whitespacesAndNewlines) }
                == ["One", "Three", "Other"])
        let shades = try made.shades(0)
        #expect(shades.at(0.08, 0.94) < 10, "the square is back at the bottom left")
        #expect(shades.at(15.0 / 306, 0.5) < 60 && shades.at(0.5, 0.5) > 245)
        let one = try await annotated(board, images, chosen: [other.id])
        #expect(one.document.pageCount == 1 && one.text(0).contains("Other"))
    }

    @Test
    func aCroppedPageIsAsBigAsWhatShows() async throws {
        let images = artwork(["a": try letterPDF(["x"])])
        let picture = Picture(
            frame: frame, asset: "a", crop: Rect(x: 0, y: 0.5, width: 0.5, height: 0.5), page: 1)
        let made = try await annotated(Board(title: "t", items: [Item(content: .picture(picture))]), images)
        #expect(made.document.page(at: 0)?.bounds(for: .mediaBox).size == CGSize(width: 306, height: 396))
    }

    @Test
    func boardsWithoutPDFPagesHaveNothingToAnnotate() async throws {
        let png = try Exporter.png(Board(title: "p"), rect: Rect(x: 0, y: 0, width: 10, height: 10))
        let board = Board(title: "t", items: [Item(content: .picture(Picture(frame: frame, asset: "a")))])
        let images = artwork(["a": png])
        await #expect(throws: Exporter.Failure.nothingToExport) { _ = try await annotated(board, images) }
    }

    @Test
    func theBoardsOwnPDFKeepsPagesAsLettersAtAnySize() async throws {
        let images = artwork(["a": try letterPDF(["Original"])])
        let small = Item(
            content: .picture(Picture(frame: Rect(x: 0, y: 0, width: 60, height: 80), asset: "a", page: 1)))
        let made = try Exported(
            try await written { [export = BoardExport(Board(title: "t", items: [small]), images: images)] in
                try await export.pdf(to: $0) { _ in }
            })
        #expect(made.document.findString("Original", withOptions: []).count == 1)
    }

    /// The export draws in strips, and away from the main thread, where the screen may be drawing the same pages.
    @Test
    func pagesAndFrameTitlesCrossTheStripsOfAPicture() async throws {
        let images = artwork(["a": try letterPDF(["Original"])])
        let editor = Editor(board: Board(title: "t"))
        editor.setText("Title", of: editor.addFrame(Rect(x: 0, y: 530, width: 700, height: 500)))
        let tall = Picture(frame: Rect(x: 20, y: 0, width: 612, height: 792), asset: "a", page: 1)
        let gone = Picture(frame: Rect(x: 640, y: 0, width: 40, height: 40), asset: "a", page: 7)
        for picture in [tall, gone] { editor.insert(.picture(picture)) }
        let board = editor.board
        let folder = try ExportFolder()
        let notes = try await BoardExport(board, images: images).png(to: folder.file("a")) { _ in }
        #expect(notes == [.missingPictures(1)], "a page the file does not have")
        let pieces = try Raster(png: folder.file("a"))
        let whole = try Raster(#require(Exporter.decode(Exporter.png(board, images: images))))
        #expect(pieces.height > 2_048 && difference(pieces.bytes, whole.bytes) == 0)

        let pdf = try Exported(
            try await written { [export = BoardExport(board, images: images)] in try await export.pdf(to: $0) { _ in } }
        )
        #expect(pdf.text(0).components(separatedBy: "Original").count == 2)
        #expect(pdf.text(0).components(separatedBy: "Title").count == 2)
    }

    @Test
    func svgEmbedsEachPageAsAPicture() async throws {
        let data = try letterPDF(["one", "two"])
        let board = Board(
            title: "t",
            items: [1, 2, 1].map { Item(content: .picture(Picture(frame: frame, asset: "a", page: $0))) })
        let svg = try #require(String(data: try await svgData(board, images: ["a": data]), encoding: .utf8))
        let pages = svg.components(separatedBy: "href=\"data:image/png;base64,").dropFirst()
            .map { $0.prefix { $0 != "\"" } }
        #expect(pages.count == 2 && Set(pages).count == 2)
        #expect(svg.contains("<use href=\"#picture1\"/>"), "the first page again")
    }
}
