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
    private func artwork(_ files: [String: Data]) -> Artwork {
        var artwork = Artwork()
        for (name, data) in files { artwork.add(data, as: name) }
        return artwork
    }

    @Test
    func theOriginalWordsStaySelectableUnderTheInk() throws {
        let images = artwork(["a": try letterPDF(["Original"])])
        let note = Item(content: .text(TextBox(frame: Rect(x: 1_020, y: 700, width: 250, height: 40), text: "Remark")))
        let away = Item(content: .text(TextBox(frame: Rect(x: 0, y: 0, width: 250, height: 40), text: "Elsewhere")))
        let behind = Item(content: .text(TextBox(frame: Rect(x: 1_020, y: 600, width: 250, height: 40), text: "Under")))
        let stroke = ink(from: Point(x: 1_020, y: 698), to: Point(x: 1_286, y: 698))
        let page = Item(content: .picture(Picture(frame: frame, asset: "a", page: 1)))
        let board = Board(title: "t", items: [behind, page, note, away, stroke])
        let made = try Exported(try Exporter.annotatedPDF(board, images: images))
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
    func pagesComeOutInOrderAndUpright() throws {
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
        let made = try Exported(try Exporter.annotatedPDF(board, images: images))
        #expect(
            (0..<made.document.pageCount).map { made.text($0).trimmingCharacters(in: .whitespacesAndNewlines) }
                == ["One", "Three", "Other"])
        let shades = try made.shades(0)
        #expect(shades.at(0.08, 0.94) < 10, "the square is back at the bottom left")
        #expect(shades.at(15.0 / 306, 0.5) < 60 && shades.at(0.5, 0.5) > 245)
        let one = try Exported(try Exporter.annotatedPDF(board, images: images, chosen: [other.id]))
        #expect(one.document.pageCount == 1 && one.text(0).contains("Other"))
    }

    @Test
    func aCroppedPageIsAsBigAsWhatShows() throws {
        let images = artwork(["a": try letterPDF(["x"])])
        let picture = Picture(
            frame: frame, asset: "a", crop: Rect(x: 0, y: 0.5, width: 0.5, height: 0.5), page: 1)
        let made = try Exported(
            try Exporter.annotatedPDF(Board(title: "t", items: [Item(content: .picture(picture))]), images: images))
        #expect(made.document.page(at: 0)?.bounds(for: .mediaBox).size == CGSize(width: 306, height: 396))
    }

    @Test
    func boardsWithoutPDFPagesHaveNothingToAnnotate() throws {
        let png = try Exporter.png(Board(title: "p"), rect: Rect(x: 0, y: 0, width: 10, height: 10))
        let board = Board(title: "t", items: [Item(content: .picture(Picture(frame: frame, asset: "a")))])
        let images = artwork(["a": png])
        #expect(throws: Exporter.Failure.nothingToExport) { try Exporter.annotatedPDF(board, images: images) }
    }

    @Test
    func theBoardsOwnPDFKeepsPagesAsLettersAtAnySize() throws {
        let images = artwork(["a": try letterPDF(["Original"])])
        let small = Item(
            content: .picture(Picture(frame: Rect(x: 0, y: 0, width: 60, height: 80), asset: "a", page: 1)))
        let made = try Exported(try Exporter.pdf(Board(title: "t", items: [small]), images: images))
        #expect(made.document.findString("Original", withOptions: []).count == 1)
    }

    @Test
    func svgEmbedsEachPageAsAPicture() throws {
        let data = try letterPDF(["one", "two"])
        let board = Board(
            title: "t",
            items: [1, 2, 1].map { Item(content: .picture(Picture(frame: frame, asset: "a", page: $0))) })
        let svg = try #require(String(data: try SVGExporter.svg(board, images: ["a": data]), encoding: .utf8))
        let pages = svg.components(separatedBy: "href=\"data:image/png;base64,").dropFirst()
            .map { $0.prefix { $0 != "\"" } }
        #expect(pages.count == 3 && Set(pages).count == 2)
    }
}
