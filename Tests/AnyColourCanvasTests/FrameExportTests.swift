import AnyColourCore
import CoreGraphics
import Foundation
import Testing

@testable import AnyColourCanvas

/// A frame saved on its own, and frames in what the whole board is saved as.
@MainActor
struct FrameExportTests {
    private func box(_ x: Double, _ y: Double, _ width: Double, _ height: Double) -> Rect {
        Rect(x: x, y: y, width: width, height: height)
    }

    /// What was drawn, by pixel.
    private struct Pixels {
        let width, height, perRow: Int
        let bytes: [UInt8]

        @MainActor
        init(_ png: Data) throws {
            let image = try #require(Exporter.decode(png))
            bytes = Array(try #require(image.dataProvider?.data) as Data)
            (width, height, perRow) = (image.width, image.height, image.bytesPerRow)
        }

        func at(_ x: Int, _ y: Int) -> [UInt8] { Array(bytes[(y * perRow + x * 4)...].prefix(3)) }
    }

    /// Dark pixels in a part of a picture drawn at 2x.
    private func darkness(_ picture: Pixels, in area: Rect) -> Int {
        var count = 0
        for y in Int(area.minY * 2)..<Int(area.maxY * 2) {
            for x in Int(area.minX * 2)..<Int(area.maxX * 2)
            where picture.at(x, y).allSatisfy({ $0 < 130 }) { count += 1 }
        }
        return count
    }

    @Test func aFrameIsExportedAloneAndToItsEdges() async throws {
        let editor = Editor(board: Board(title: "t"))
        let frame = editor.addFrame(box(100, 100, 300, 200))
        editor.insert(.sticky(Sticky(frame: box(120, 120, 60, 60), color: .red)))
        // Over the frame but not in it: its middle is outside.
        editor.insert(.shape(Shape(kind: .rectangle, frame: box(380, 100, 400, 200), fill: .black)))
        let item = try #require(editor.item(frame))
        let (board, area) = try #require(editor.board.excerpt(of: [item]))
        #expect(area == box(100, 100, 300, 200) && board.items.count == 2)
        let picture = try Pixels(await written { try await BoardExport(board).png(of: area, to: $0) { _ in } })
        #expect(picture.width == 600 && picture.height == 400)
        let note = picture.at(100, 100)
        #expect(note[0] > 200 && note[1] < 100)
        #expect(picture.at(580, 200).allSatisfy { $0 > 220 }, "what lay over it is left out")

        let pdf = try await written { try await BoardExport(board).pdf(to: $0) { _ in } }
        let provider = try #require(CGDataProvider(data: pdf as CFData))
        let document = try #require(CGPDFDocument(provider))
        #expect(document.numberOfPages == 1)
        #expect(document.page(at: 1)?.getBoxRect(.mediaBox) == CGRect(x: 0, y: 0, width: 300, height: 200))
    }

    @Test func theTitleIsAboveTheFrameAndNotInIt() async throws {
        let editor = Editor(board: Board(title: "t"))
        let frame = editor.addFrame(box(20, 50, 200, 100))
        editor.setText("Wide MMMM", of: frame)
        let area = box(0, 0, 300, 200)
        let named = try Pixels(
            await written { [board = editor.board] in try await BoardExport(board).png(of: area, to: $0) { _ in } })
        #expect(darkness(named, in: box(20, 24, 120, 22)) > 200)
        #expect(darkness(named, in: box(30, 60, 180, 80)) == 0)
        // Too long a title ends at the frame's side.
        editor.setText(String(repeating: "MMMM ", count: 40), of: frame)
        let long = try Pixels(
            await written { [board = editor.board] in try await BoardExport(board).png(of: area, to: $0) { _ in } })
        #expect(darkness(long, in: box(150, 24, 60, 22)) > 100 && darkness(long, in: box(222, 0, 70, 50)) == 0)
        #expect(darkness(long, in: box(0, 0, 300, 24)) == 0, "it stays on one line")
    }

    @Test func titlesCanBeReadOnLightAndDarkBoards() {
        for light in [RGBA.white, .yellow] { #expect(BoardRenderer.titleColor(on: light).r < 0.5) }
        for dark in [RGBA.black, .purple, BoardRenderer.darkBackground] {
            #expect(BoardRenderer.titleColor(on: dark).r > 0.5)
        }
    }

    @Test func svgAndJSONCanvasKeepTheFrameAndItsTitle() async throws {
        let editor = Editor(board: Board(title: "t"))
        let frame = editor.addFrame(box(0, 0, 300, 200))
        editor.setText("Plans & <more>", of: frame)
        let note = editor.insert(.sticky(Sticky(frame: box(20, 20, 60, 60), text: "one")))
        let svg = String(bytes: try await svgData(editor.board, images: [:]), encoding: .utf8) ?? ""
        #expect(svg.components(separatedBy: "Plans &amp; &lt;more&gt;").count == 2, "once, above the frame")

        let json = try JSONSerialization.jsonObject(with: JSONCanvas.export(editor.board)) as? [String: Any]
        let nodes = try #require(json?["nodes"] as? [[String: Any]])
        #expect(nodes.map { $0["type"] as? String } == ["group", "text"])
        #expect(nodes[0]["label"] as? String == "Plans & <more>" && nodes[1]["id"] as? String == note.uuidString)
    }

    @Test func framesAreLeftOutOfCombinedShapes() {
        let editor = Editor(board: Board(title: "t"))
        let frame = editor.addFrame(box(0, 0, 300, 200))
        editor.insert(.shape(Shape(kind: .ellipse, frame: box(20, 20, 60, 60))))
        editor.insert(.shape(Shape(kind: .ellipse, frame: box(50, 20, 60, 60))))
        editor.selectAll()
        editor.combine(.unite)
        #expect(editor.board.items.count == 2 && editor.item(frame)?.isContainer == true)
        #expect(editor.selectedItems.first?.meta.container == frame)
    }
}
