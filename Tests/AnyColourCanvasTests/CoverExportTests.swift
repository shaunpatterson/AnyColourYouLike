import AnyColourCore
import CoreGraphics
import Foundation
import PDFKit
import Testing

@testable import AnyColourCanvas

/// What is under a cover must not be in a file that is meant to hide it: not in its pixels, nor in words that
/// somebody could select or search for.
@MainActor
struct CoverExportTests {
    private static let half = Rect(x: 200, y: 0, width: 160, height: 100)

    /// A question, an answer under a cover, and an answer of which a cover hides the left half, which is red.
    private func quiz() -> Board {
        let editor = Editor(board: Board(title: "Quiz"))
        editor.insert(
            .text(TextBox(frame: Rect(x: 0, y: -60, width: 190, height: 60), text: "Capital of France?")))
        editor.insert(.sticky(Sticky(frame: Rect(x: 0, y: 60, width: 100, height: 60), text: "Paris", color: .red)))
        editor.coverSelection()
        var table = Table(frame: Self.half, rows: 1, columns: 2)
        table.cells = ["Rome", "Italy"]
        table.restyle([0]) { $0.fill = .red }
        table.restyle([1]) { $0.fill = .blue }
        editor.insert(.table(table))
        let left = Rect(x: Self.half.x - 5, y: -5, width: Self.half.width / 2 + 5, height: 110)
        editor.insert(.shape(Shape(kind: .rectangle, frame: left, fill: .gray, stroke: nil)))
        editor.setCover(true)
        editor.insert(.text(TextBox(frame: Rect(x: 0, y: 200, width: 100, height: 60), text: "Name")))
        return editor.board
    }

    private func words(_ data: Data) throws -> String { try #require(PDFDocument(data: data)).string ?? "" }

    /// How many pixels are of a colour, give or take a little.
    private func count(_ color: RGBA, in data: Data) throws -> Int {
        let image = try #require(Exporter.decode(data))
        let space = try #require(CGColorSpace(name: CGColorSpace.sRGB))
        let context = try #require(CGContext.screenBitmap(width: image.width, height: image.height, space: space))
        context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        let start = try #require(context.data)
        let bytes = UnsafeRawBufferPointer(start: start, count: context.bytesPerRow * image.height)
        let wanted = [color.b, color.g, color.r].map { Int(($0 * 255).rounded()) }
        return stride(from: 0, to: bytes.count, by: 4).count { place in
            (0..<3).allSatisfy { abs(Int(bytes[place + $0]) - wanted[$0]) < 12 }
        }
    }

    @Test func aCoveredPDFHoldsNoHiddenWords() async throws {
        let covered = BoardExport(quiz(), images: [:], covers: .covered)
        let text = try words(try await written { try await covered.pdf(to: $0) { _ in } })
        #expect(text.contains("Capital of France?") && text.contains("Name"))
        for hidden in ["Paris", "Rome"] { #expect(!text.contains(hidden)) }
        let revealed = BoardExport(quiz(), images: [:], covers: .revealed)
        let all = try words(try await written { try await revealed.pdf(to: $0) { _ in } })
        for word in ["Paris", "Rome", "Italy"] { #expect(all.contains(word)) }
    }

    @Test func aCoveredPictureShowsTheOpenHalfAndNotTheOther() async throws {
        let covered = BoardExport(quiz(), images: [:], covers: .covered)
        let png = try await written { try await covered.png(of: nil, to: $0) { _ in } }
        #expect(try count(.red, in: png) == 0)
        #expect(try count(.blue, in: png) > 1_000, "what the cover leaves open still shows")
        let revealed = BoardExport(quiz(), images: [:], covers: .revealed)
        let all = try await written { try await revealed.png(of: nil, to: $0) { _ in } }
        #expect(try count(.red, in: all) > 1_000)
    }

    @Test func aCoveredSVGHoldsNeitherTheWordsNorThePixels() async throws {
        let covered = BoardExport(quiz(), images: [:], covers: .covered)
        let svg = try await written { try await covered.svg(to: $0, files: [:]) { _ in } }
        let text = try #require(String(data: svg, encoding: .utf8))
        #expect(!text.contains("Paris") && !text.contains("Rome") && text.contains("Name"))
        let start = try #require(text.range(of: "base64,"))
        let picture = try #require(Data(base64Encoded: String(text[start.upperBound...].prefix { $0 != "\"" })))
        #expect(text.components(separatedBy: "base64,").count == 2, "only the half covered table is a picture")
        #expect(try count(.red, in: picture) == 0)
        #expect(try count(.blue, in: picture) > 1_000)
    }

    @Test func aCoveredWebPageHoldsNoneOfItAnywhere() async throws {
        var board = quiz()
        let clip = FileCard(frame: Rect(x: 0, y: 60, width: 90, height: 50), asset: "a", name: "Paris.m4a")
        let place = try #require(board.items.firstIndex { $0.text == "Paris" })
        board.items.insert(Item(content: .file(clip)), at: place)
        board.appearance = .dark
        func page(_ choice: CoverChoice) async throws -> String {
            let export = BoardExport(board.asItLooks, images: [:], covers: choice)
            let sounds = ["a": WebClip(type: "audio/mp4", data: Data("la".utf8))]
            let data = try await written { try await export.webPage(to: $0, files: [:], clips: sounds) { _ in } }
            return try #require(String(data: data, encoding: .utf8))
        }
        let (covered, revealed) = (try await page(.covered), try await page(.revealed))
        for hidden in ["Paris", "Rome", Data("la".utf8).base64EncodedString()] {
            #expect(!covered.contains(hidden) && revealed.contains(hidden), "\(hidden)")
        }
        #expect(covered.contains("Name"))
    }

    /// Words too long for a note go on below it, where a cover may be all there is over them.
    @Test func wordsThatSpillUnderACoverAreHiddenToo() async throws {
        let editor = Editor(board: Board(title: "Quiz"))
        let note = Rect(x: 0, y: 0, width: 120, height: 40)
        editor.insert(.sticky(Sticky(frame: note, text: "The capital of France is of course Paris")))
        let below = Rect(x: -5, y: 50, width: 130, height: 200)
        editor.insert(.shape(Shape(kind: .rectangle, frame: below, fill: .gray, stroke: nil)))
        editor.setCover(true)
        let export = BoardExport(editor.board, images: [:], covers: .covered)
        let text = try words(try await written { try await export.pdf(to: $0) { _ in } })
        #expect(!text.contains("Paris"))
        let page = try await written { try await export.webPage(to: $0, files: [:], clips: [:]) { _ in } }
        #expect(!page.contains(Data("Paris".utf8)))
    }

    @Test func jsonCanvasLeavesOutWhatIsEvenPartlyCovered() {
        let board = quiz().withoutCovered
        #expect(board.items.map(\.text).filter { !$0.isEmpty } == ["Capital of France?", "Name"])
    }

    @Test func handwritingAndPicturesUnderACoverAreCutOutToo() async throws {
        let space = try #require(CGColorSpace(name: CGColorSpace.sRGB))
        let context = try #require(CGContext.screenBitmap(width: 200, height: 100, space: space))
        context.setFillColor(RGBA.red.cgColor)
        context.fill(CGRect(x: 0, y: 0, width: 100, height: 100))
        context.setFillColor(RGBA.blue.cgColor)
        context.fill(CGRect(x: 100, y: 0, width: 100, height: 100))
        let image = try #require(context.makeImage())
        let editor = Editor(board: Board(title: ""))
        editor.insert(.picture(Picture(frame: Rect(x: 0, y: 0, width: 200, height: 100), asset: "a")))
        editor.insert(.shape(Shape(kind: .rectangle, frame: Rect(x: -5, y: -5, width: 105, height: 110), stroke: nil)))
        editor.setCover(true)
        let export = BoardExport(editor.board, images: ["a": image], covers: .covered)
        let content = try await export.content()
        #expect(content.source.images["a"] == nil, "the whole picture is not in the file")
        let pdf = try await written { try await export.pdf(to: $0) { _ in } }
        let page = try #require(PDFDocument(data: pdf)?.page(at: 0))
        let shown = page.thumbnail(of: CGSize(width: 400, height: 220), for: .mediaBox)
        #if canImport(AppKit)
            let png = try #require(shown.tiffRepresentation)
            #expect(try count(.red, in: png) == 0)
        #endif
    }

    @Test func aBoardWithoutCoversIsWrittenAsItIs() async throws {
        var board = quiz()
        board.items.removeAll(where: \.isCover)
        let content = try await BoardExport(board, images: [:], covers: .covered).content()
        #expect(content.board.items == board.items)
    }
}
