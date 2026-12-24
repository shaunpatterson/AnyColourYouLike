import AnyColourCore
import CoreGraphics
import Foundation
import PDFKit
import Testing

@testable import AnyColourCanvas

private let frame = Rect(x: 0, y: 0, width: 306, height: 396)

private typealias Picture = AnyColourCore.Picture

private func item(_ picture: Picture) -> Item { Item(content: .picture(picture)) }

@MainActor
private func artwork(_ data: Data) -> Artwork {
    var made = Artwork()
    made.add(data, as: "a")
    return made
}

@MainActor
@Suite
struct PDFFileTests {
    @Test
    func aPageStaysSharpWhereABitmapOfItBlurs() throws {
        let data = try letterPDF(["Sharp"])
        let file = try PDFFile(data)
        // What boards held before: the page at two pixels to the point.
        let old: Artwork = ["b": try #require(file.bitmap(ofPage: 1, longest: 1_584))]
        // Across the right edge of the black square, at sixty-four pixels to the unit.
        let area = Rect(x: 47, y: 380, width: 6, height: 6)
        func softPixels(_ asset: String, _ images: Artwork) throws -> Int {
            let shades = try screen(
                [item(Picture(frame: frame, asset: asset, page: 1))], area, scale: 64, images: images)
            #expect(shades.at(0.1, 0.5) < 20 && shades.at(0.9, 0.5) > 235)
            return (0..<shades.width).count { (20...235).contains(shades[$0, shades.height / 2]) }
        }
        let (sharp, blurred) = (try softPixels("a", artwork(data)), try softPixels("b", old))
        #expect(sharp <= 2 && blurred >= 6, "\(sharp) against \(blurred)")
    }

    @Test
    func smallAndLargePagesLookTheSame() throws {
        let images = artwork(try letterPDF(["x"]))
        let picture = item(Picture(frame: frame, asset: "a", page: 1))
        for scale in [0.2, 1, 3, 6] {
            let shades = try screen([picture], frame, scale: scale, images: images)
            #expect(shades.at(0.08, 0.94) < 10, "the square is at the bottom left at \(scale)")
            #expect(shades.at(0.08, 0.5) > 245 && shades.at(0.9, 0.94) > 245, "\(scale)")
        }
    }

    @Test
    func eachPictureShowsItsOwnPageCroppedAndMirrored() throws {
        let blank = try changed(try letterPDF(["one", "two"]), options: [:]) { document in
            // Only the second page keeps its square.
            document.page(at: 0)?.setBounds(CGRect(x: 0, y: 200, width: 612, height: 592), for: .cropBox)
        }
        let images = artwork(blank)
        #expect(
            try screen([item(Picture(frame: frame, asset: "a", page: 1))], frame, scale: 1, images: images)
                .at(0.08, 0.94) > 245)
        var second = Picture(frame: frame, asset: "a", page: 2)
        #expect(try screen([item(second)], frame, scale: 1, images: images).at(0.08, 0.94) < 10)
        second.flipHorizontal = true
        #expect(try screen([item(second)], frame, scale: 1, images: images).at(0.92, 0.94) < 10)
        // The bottom left quarter: the square now reaches a third of the way across.
        second.flipHorizontal = nil
        second.crop = Rect(x: 0, y: 0.5, width: 0.5, height: 0.5)
        for scale in [1.0, 8] {
            let shades = try screen([item(second)], frame, scale: scale, images: images)
            #expect(shades.at(0.28, 0.8) < 10 && shades.at(0.36, 0.8) > 245, "\(scale)")
        }
        // Pages that are not there, and nonsense from a stranger, draw a grey box.
        let missing = try screen([item(Picture(frame: frame, asset: "a", page: 9))], frame, scale: 1, images: images)
        #expect((200...230).contains(missing.at(0.5, 0.5)))
        second.crop = Rect(x: 0, y: 0, width: 0, height: -5)
        #expect(try screen([item(second)], frame, scale: 1, images: images).at(0.08, 0.94) < 10)
    }

    @Test
    func turnedPagesAndPagesNotStartingAtZeroAreUpright() throws {
        let data = try letterPDF(["turned"], page: CGRect(x: 300, y: -50, width: 612, height: 792))
        let plain = try PDFFile(data)
        #expect(plain.size(ofPage: 1) == CGSize(width: 612, height: 792))
        #expect(try Shades(try #require(plain.bitmap(ofPage: 1, longest: 400))).at(0.08, 0.94) < 10)
        let turned = try PDFFile(try changed(data, options: [:]) { $0.page(at: 0)?.rotation = 90 })
        #expect(turned.size(ofPage: 1) == CGSize(width: 792, height: 612))
        // Clockwise: what was at the bottom left is at the top left.
        let shades = try Shades(try #require(turned.bitmap(ofPage: 1, longest: 400)))
        #expect(shades.at(0.06, 0.08) < 10 && shades.at(0.06, 0.9) > 245)
        func words(from x: Double) -> String {
            turned.text(in: PDFFile.Part(page: 1, crop: Rect(x: x, y: 0, width: 0.5, height: 1)))
        }
        #expect(words(from: 0.5) == "turned" && words(from: 0).isEmpty)
    }

    @Test
    func boardsWithBitmapsDrawAsTheyDid() throws {
        let png = try Exporter.png(
            Board(title: "p", items: [Item(content: .shape(Shape(kind: .rectangle, frame: frame, fill: .black)))]),
            rect: Rect(x: 0, y: 0, width: 612, height: 396))
        let images = artwork(png)
        #expect(images["a"] != nil && images.pdf("a") == nil)
        let shades = try screen([item(Picture(frame: frame, asset: "a"))], frame, scale: 1, images: images)
        #expect(shades.at(0.4, 0.5) < 10 && shades.at(0.6, 0.5) > 245)
    }

    // MARK: Files that cannot be used

    @Test
    func unusableFilesSayWhatIsWrong() throws {
        let good = try letterPDF(["secret"])
        let locked = try changed(good, options: [.userPasswordOption: "open", .ownerPasswordOption: "own"]) { _ in }
        #expect(throws: PDFFile.Problem.locked) { try PDFFile(locked) }
        for damaged in [Data(), Data("%PDF-1.7".utf8), Data("%PDF-1.4\n1 0 obj <<".utf8), good.prefix(40)] {
            #expect(throws: PDFFile.Problem.damaged) { try PDFFile(damaged) }
        }
        #expect(throws: PDFFile.Problem.tooLarge) { try PDFFile(good + Data(count: PDFFile.byteLimit)) }
        // Only printing and copying are restricted: it opens for anyone.
        let restricted = try changed(good, options: [.ownerPasswordOption: "own"]) { _ in }
        #expect(try PDFFile(restricted).pageCount == 1)
    }

    @Test
    func aPageOfAbsurdSizeIsNotDrawn() throws {
        for box in [CGRect(x: 0, y: 0, width: 1e7, height: 1e7), CGRect(x: 0, y: 0, width: 612, height: 0.01)] {
            guard let file = try? PDFFile(try letterPDF(["x"], page: box)) else { continue }
            #expect(file.size(ofPage: 1) == nil && file.bitmap(ofPage: 1, longest: 100) == nil)
        }
        let file = try PDFFile(try letterPDF(["x"]))
        for page in [0, -1, 2, .max, .min] { #expect(file.size(ofPage: page) == nil) }
    }

    @Test
    func wordsAreReadPageByPage() async throws {
        let data = try letterPDF(["alpha  beta", "", "gamma"])
        let parts = [1, 2, 3, 40].map { PDFFile.Part(page: $0, crop: Rect(x: 0, y: 0, width: 1, height: 1)) }
        let found = await PDFFile.words(in: data, Set(parts))
        #expect(found.keys.count == 2 && found[parts[0]]?.hasPrefix("alpha") == true && found[parts[2]] == "gamma")
        let lower = PDFFile.Part(page: 1, crop: Rect(x: 0, y: 0.5, width: 1, height: 0.5))
        #expect(await PDFFile.words(in: data, [lower]).isEmpty, "only the part that shows")
        #expect(await PDFFile.words(in: Data("junk".utf8), Set(parts)).isEmpty)
    }
}
