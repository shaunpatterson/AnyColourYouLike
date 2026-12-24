import AnyColourCore
import CoreGraphics
import Foundation
import PDFKit
import Testing

@testable import AnyColourCanvas

@MainActor
struct GraphDrawingTests {
    nonisolated private static let frame = Rect(x: 20, y: 30, width: 220, height: 160)

    private func graph(_ formulas: String..., in frame: Rect = frame) -> Shape {
        Shape(Graph(x: GraphSpan(-2, 2), y: GraphSpan(-2, 2)), of: formulas, in: frame)
    }

    private func board(_ shape: Shape) -> Board {
        var board = Board(title: "t", items: [Item(content: .shape(shape))])
        board.showsGrid = false
        return board
    }

    /// Where a point of the plane is on the board.
    private func place(_ x: Double, _ y: Double, on shape: Shape) throws -> Point {
        let plot = try #require(GraphPicture.of(shape)).plot
        return Point(
            x: shape.frame.x + plot.minX + (x + 2) / 4 * plot.width,
            y: shape.frame.y + plot.minY + (2 - y) / 4 * plot.height)
    }

    /// Whether there is any blue, the color of the first curve, within a point and a half.
    private func isBlue(_ bytes: [UInt8], at p: Point) -> Bool {
        let row = bytes.count / (Int(Canvas.size.height) * 2)
        return (-3...3).contains { dy in
            (-3...3).contains { dx in
                let i = (Int(p.y * 2) + dy) * row + (Int(p.x * 2) + dx) * 4
                // Whichever way round the bytes are.
                return abs(Int(bytes[i]) - Int(bytes[i + 2])) > 100
            }
        }
    }

    private func check(_ bytes: [UInt8], _ shape: Shape, _ comment: Comment) throws {
        for x in [0.6, 1, 1.5, -0.6, -1, -1.5] {
            #expect(try isBlue(bytes, at: place(x, 1 / x, on: shape)), "\(comment): 1/x at \(x)")
        }
        // No line where the curve jumps from the bottom to the top.
        for y in [-1.5, -0.7, 0.7, 1.5] { #expect(try !isBlue(bytes, at: place(0, y, on: shape)), "\(comment)") }
    }

    @Test func aGraphIsTheSameOnScreenAndInAPDFThatHoldsNoPictures() async throws {
        let shape = graph("y = 1/x")
        let area = Rect(x: 0, y: 0, width: Canvas.size.width, height: Canvas.size.height)
        let screen = try Canvas.bytes { BoardRenderer().draw(board(shape), visible: area, in: $0) }
        try check(screen, shape, "screen")

        let made = board(shape)
        let data = try await written { try await BoardExport(made).pdf(to: $0) { _ in } }
        let document = try #require(PDFDocument(data: data))
        #expect(document.string?.contains("y = 1/x") == true, "the formula can be searched for")
        #expect(!data.contains(Data("/Image".utf8)))
        let page = try #require(document.page(at: 0)?.pageRef)
        let box = page.getBoxRect(.mediaBox)
        let content = try #require(Exporter.contentRect(made))
        let paper = try Canvas.bytes { context in
            context.setFillColor(gray: 1, alpha: 1)
            context.fill(area.cgRect)
            context.translateBy(x: content.x, y: content.y + box.height)
            context.scaleBy(x: 1, y: -1)
            context.drawPDFPage(page)
        }
        try check(paper, shape, "PDF")
    }

    @Test func aGraphInSVGIsMadeOfPathsAndWords() async throws {
        let svg = try #require(
            String(
                bytes: try await svgData(board(graph("y = tan(5x)", "y = x & 1", "y = x²")), images: [:]),
                encoding: .utf8))
        let document = try XMLDocument(xmlString: svg)
        let texts = try document.nodes(forXPath: "//*[local-name()='text']").compactMap(\.stringValue)
        #expect(texts.contains("y = tan(5x)") && texts.contains("y = x²") && texts.contains("y = x & 1"))
        #expect(texts.contains("−2") && texts.contains("2"))
        let paths = try document.nodes(forXPath: "//*[local-name()='g'][@clip-path]/*[local-name()='path']/@d")
        // A line for each branch of the tangent, and nothing for what is not a formula.
        #expect(paths.map { $0.stringValue?.count { $0 == "M" } } == [7, 1])
        #expect(!svg.contains("nan") && !svg.contains("inf") && !svg.contains("<image"))
    }

    @Test func aGraphOnAWhiteCardTurnsDarkWithTheBoard() throws {
        let shape = graph("y = 1/x")
        let area = Rect(x: 0, y: 0, width: Canvas.size.width, height: Canvas.size.height)
        func level(_ shape: Shape) throws -> Int {
            let bytes = try Canvas.bytes { BoardRenderer(dark: true).draw(board(shape), visible: area, in: $0) }
            let row = bytes.count / (Int(Canvas.size.height) * 2)
            return Int(bytes[Int(shape.frame.y + 5) * 2 * row + Int(shape.frame.x + 5) * 8 + 1])
        }
        #expect(try level(shape) < 50)
        var note = shape
        note.fill = .yellow
        #expect(try level(note) > 200, "a color somebody chose stays")
    }

    @Test func aChangedGraphIsDrawnAgain() async throws {
        let canvas = Canvas(board(graph("y = x")))
        canvas.frame.viewport = Viewport()
        let id = canvas.editor.board.items[0].id
        func change(_ body: @escaping (inout Shape) -> Void) -> (Canvas) -> Void {
            { canvas in
                canvas.editor.update(id) { content in
                    guard case .shape(var shape) = content else { return }
                    body(&shape)
                    content = .shape(shape)
                }
            }
        }
        try await canvas.expectNothingStale(after: [
            ("another formula", change { $0.text = "y = -x" }),
            ("another color", change { $0.graph?.colors = [.red] }),
            ("another range", change { $0.graph?.x = GraphSpan(0, 1) }),
            ("larger numbers", change { $0.textStyle.size = 20 }),
            ("another size", change { $0.frame.width = 120 }),
            ("only a box", change { $0.graph = nil }),
        ])
    }

    @Test(arguments: [
        Rect(x: 0, y: 0, width: 0, height: 0), Rect(x: 0, y: 0, width: -50, height: 90),
        Rect(x: 0, y: 0, width: 41, height: 41), Rect(x: 0, y: 0, width: 1e300, height: 1e300),
        Rect(x: 0, y: 0, width: 50, height: 9e5), Rect(x: 0, y: 0, width: 9e5, height: 50),
    ])
    func noSizeIsTooStrangeToDraw(frame: Rect) throws {
        for size in [0, -3, 13, 1e9] {
            var shape = graph(
                "y = 1/x", "sin(1000x)", "x^2 + y^2 = 1", String(repeating: "(", count: 100_000), in: frame)
            shape.textStyle.size = size
            let bytes = try Canvas.bytes { BoardRenderer().drawAlone(shape, in: $0) }
            #expect(!bytes.isEmpty)
            for label in GraphPicture.of(shape)?.labels ?? [] { #expect(label.words.count <= 201) }
        }
    }

    @Test func aFormulaTooLongForItsRowIsCutShort() throws {
        let long = "y = " + Array(repeating: "x", count: 60).joined(separator: " + ")
        let picture = try #require(GraphPicture.of(graph(long)))
        let label = try #require(picture.labels.last)
        #expect(label.words.hasSuffix("…") && label.box.maxX <= 220 && label.words.hasPrefix("y = x + x"))
    }
}
