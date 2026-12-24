import AnyColourCore
import CoreGraphics
import Foundation
import Testing

@testable import AnyColourCanvas

struct PrintTests {
    private static let mm = 72 / 25.4

    /// A page of a PDF as dots of ink, four to the point.
    private struct Page {
        let size: CGSize
        private let dark: Set<Int>
        private let width: Int

        init(_ file: Data, _ number: Int) throws {
            let provider = try #require(CGDataProvider(data: file as CFData))
            let page = try #require(CGPDFDocument(provider)?.page(at: number))
            size = page.getBoxRect(.mediaBox).size
            width = Int(size.width.rounded(.up)) * 4
            let height = Int(size.height.rounded(.up)) * 4
            var bytes = [UInt8](repeating: 255, count: width * height)
            let context = try #require(
                CGContext(
                    data: &bytes, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width,
                    space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue))
            context.setFillColor(gray: 1, alpha: 1)
            context.fill(CGRect(x: 0, y: 0, width: width, height: height))
            context.scaleBy(x: 4, y: 4)
            context.drawPDFPage(page)
            context.flush()
            let start = try #require(context.data).assumingMemoryBound(to: UInt8.self)
            dark = Set((0..<width * height).filter { start[$0] < 128 })
        }

        /// Where there is ink inside `area`, in points from the top left.
        func ink(in area: Rect) -> Rect? {
            let dots = dark.map { Point(x: Double($0 % width) / 4, y: Double($0 / width) / 4) }.filter(area.contains)
            guard let first = dots.first else { return nil }
            let box = dots.reduce(Rect(first, first)) { $0.union(Rect($1, $1)) }
            return Rect(x: box.x, y: box.y, width: box.width + 0.25, height: box.height + 0.25)
        }
    }

    private func bar(_ frame: Rect) -> Item {
        Item(content: .shape(Shape(kind: .rectangle, frame: frame, fill: .black)))
    }

    private func printed(_ board: Board, _ sheets: [PrintSheet]) async throws -> Data {
        try await written { try await BoardExport(board).print(sheets, to: $0) { _ in } }
    }

    @Test func aHundredMillimetresPrintAsAHundredMillimetres() async throws {
        for paper in [PaperSize.a4, .letter] {
            let page = paper.rect(sideways: false).offsetBy(Point(x: 1_000, y: 500))
            let board = Board(
                title: "t", items: [bar(Rect(x: 1_100, y: 600, width: 100 * Self.mm, height: 10 * Self.mm))])
            let sheets = try #require(PrintLayout(paper: paper, way: .fitted).sheets(for: [page]))
            let result = try Page(try await printed(board, sheets), 1)
            #expect(abs(result.size.width - paper.width) < 0.01 && abs(result.size.height - paper.height) < 0.01)
            let ink = try #require(result.ink(in: Rect(x: 0, y: 0, width: 900, height: 900)))
            #expect(abs(ink.width - 100 * Self.mm) < 0.5 && abs(ink.height - 10 * Self.mm) < 0.5)
            #expect(abs(ink.x - 100) < 0.5 && abs(ink.y - 100) < 0.5)
        }
    }

    @Test func aPosterGoesOnWhereTheLastSheetEndedAndSaysWhereToCut() async throws {
        // One bar across two sheets, twice as large as on the board.
        let area = Rect(x: 0, y: 0, width: 400, height: 200)
        let board = Board(title: "t", items: [bar(Rect(x: 50, y: 80, width: 300, height: 20))])
        let sheets = try #require(PrintLayout(paper: .letter, way: .poster(scale: 2)).sheets(for: [area]))
        #expect(sheets.count == 2)
        let file = try await printed(board, sheets)
        var covered = 0.0
        for (number, sheet) in sheets.enumerated() {
            let page = try Page(file, number + 1)
            let ink = try #require(page.ink(in: sheet.place.insetBy(1)))
            #expect(abs(ink.height - 40) < 0.5 && abs(ink.y - (sheet.place.y + 160)) < 0.5)
            covered += ink.width
            // The marks, and nothing of the board, are outside.
            let left = Rect(x: 0, y: 0, width: sheet.place.x - 2, height: sheet.size.height)
            let marks = try #require(page.ink(in: left), "no cut marks on sheet \(number + 1)")
            #expect(abs(marks.y - sheet.place.minY) < 1 && abs(marks.maxY - sheet.place.maxY) < 1)
        }
        #expect(abs(covered - 600 - 72 / 2.54) < 2.5, "the strip where the sheets meet is on both")
    }

    @Test func thePaperOfAPageIsPrintedAndWrittenAsLines() async throws {
        let page = PaperSize.a4.rect(sideways: false)
        var shape = Shape(kind: .rectangle, frame: page, fill: nil, stroke: .gray, text: "Page")
        (shape.container, shape.ruling) = (true, .cornell)
        let board = Board(title: "t", items: [Item(content: .shape(shape))])
        let count = Ruling.cornell.lines(in: page).count
        let svg = try #require(String(data: try await svgData(board, images: [:]), encoding: .utf8))
        let path = try #require(svg.components(separatedBy: "<path ").last { $0.contains("fill=\"none\"") })
        #expect(path.count { $0 == "M" } == count)
        var plain = board
        shape.ruling = nil
        plain.items[0].content = .shape(shape)
        let sheets = try #require(PrintLayout(paper: .a4, way: .fitted).sheets(for: [page]))
        let (ruled, blank) = (try await printed(board, sheets), try await printed(plain, sheets))
        #expect(ruled.count > blank.count)
    }
}

@MainActor
struct PageDrawingTests {
    @Test func hexagonsStayInPlaceWhileTheBoardMoves() throws {
        var board = Board(title: "t")
        board.paper = .hexagons
        let canvas = Canvas(board)
        let before = try canvas.draw()
        #expect(Set(before).count > 3, "there are lines")
        // One cell to the side, and all of it looks the same.
        canvas.frame.viewport.origin.x += 60
        #expect(difference(before, try canvas.draw()) == 0)
        #expect(difference(try canvas.draw(), try canvas.drawAfresh()) == 0)
    }

    @Test func thePatternOfTheBoardStopsAtAPage() throws {
        var board = Board(title: "t")
        board.paper = .grid
        let bare = try Canvas(board).draw()
        var shape = Shape(kind: .rectangle, frame: Rect(x: -50, y: -50, width: 900, height: 900), fill: nil)
        shape.container = true
        board.items = [Item(content: .shape(shape))]
        let paged = try Canvas(board).draw()
        #expect(
            paged.allSatisfy { $0 == 255 }, "all of it is blank paper")
        #expect(difference(bare, paged) > 500)
        shape.fill = RGBA(r: 1, g: 1, b: 1, a: 0.01)
        board.items = [Item(content: .shape(shape))]
        #expect(difference(try Canvas(board).draw(), bare) == 0, "a frame lets it through")
    }
}
