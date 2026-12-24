import CoreGraphics
import Foundation
import Testing

@testable import AnyColourCanvas
@testable import AnyColourCore

/// Lines that people have drawn look as they did before there were knowledge maps.
struct OldLineLookTests {
    private static let size = (width: 400, height: 200)

    private static var line: Connector {
        var arrow = Connector(
            start: .init(point: Point(x: 20, y: 60), arrow: true),
            end: .init(point: Point(x: 380, y: 150), arrow: true),
            color: .red, lineWidth: 9)
        arrow.label = "leads to"
        return arrow
    }

    private func pixels(_ draw: (CGContext) -> Void) throws -> [UInt8] {
        let (width, height) = Self.size
        let space = try #require(CGColorSpace(name: CGColorSpace.sRGB))
        let context = try #require(
            CGContext(
                data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4, space: space,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.translateBy(x: 0, y: Double(height))
        context.scaleBy(x: 1, y: -1)
        draw(context)
        let start = try #require(context.data)
        return Array(UnsafeRawBufferPointer(start: start, count: width * height * 4))
    }

    /// The whole of what drew a line before, put down here so that it does not change along with what draws one now.
    private func drawAsBefore(_ line: Connector, in context: CGContext) {
        let ends = [line.start.point, line.end.point].map { CGPoint(x: $0.x, y: $0.y) }
        context.setStrokeColor(line.color.cgColor)
        context.setFillColor(line.color.cgColor)
        context.setLineWidth(line.lineWidth)
        context.setLineCap(.round)
        context.setLineJoin(.round)
        context.addLines(between: ends)
        context.strokePath()
        for (tip, previous) in [(ends[1], ends[0]), (ends[0], ends[1])] {
            let angle = atan2(tip.y - previous.y, tip.x - previous.x)
            context.move(to: tip)
            for side in [-1.0, 1.0] {
                let a = angle + .pi - side * .pi / 7
                let length = 12 + line.lineWidth
                context.addLine(to: CGPoint(x: tip.x + length * cos(a), y: tip.y + length * sin(a)))
            }
            context.fillPath()
        }
        let words = line.label ?? ""
        let width = Double(words.count) * 8 + 24
        let box = Rect(
            x: (ends[0].x + ends[1].x) / 2 - width / 2, y: (ends[0].y + ends[1].y) / 2 - 16, width: width, height: 32)
        context.setFillColor(CGColor(gray: 1, alpha: 1))
        context.addPath(CGPath(roundedRect: box.cgRect, cornerWidth: 8, cornerHeight: 8, transform: nil))
        context.fillPath()
        BoardRenderer().drawText(
            words, TextStyle(size: 13, alignment: .center), in: box, centred: true, context: context)
    }

    @MainActor @Test(arguments: [RGBA.white, .yellow, .black])
    func aThickLabelledArrowIsDrawnAsItAlwaysWas(canvas: RGBA) throws {
        let area = Rect(x: 0, y: 0, width: Double(Self.size.width), height: Double(Self.size.height))
        let item = Item(content: .connector(Self.line))
        let board = Board(title: "", items: [item], background: canvas, showsGrid: false)
        let before = try pixels { context in
            context.setFillColor(canvas.cgColor)
            context.fill(area.cgRect)
            drawAsBefore(Self.line, in: context)
        }
        #expect(try pixels { BoardRenderer().draw(board, visible: area, in: $0) } == before)

        // The same line on a map is what looks new.
        var next = board
        next.items[0].meta.mapPart = MapPart(.earth, LineKind.strong)
        #expect(try pixels { BoardRenderer().draw(next, visible: area, in: $0) } != before)
    }

    @Test func anSVGHasTheWhitePlateAndTheSmallHeadToo() async throws {
        let board = Board(title: "", items: [Item(content: .connector(Self.line))], background: .yellow)
        let url = FileManager.default.temporaryDirectory.appending(path: "\(UUID().uuidString).svg")
        defer { try? FileManager.default.removeItem(at: url) }
        _ = try await BoardExport(board, images: [:]).svg(to: url, files: [:]) { _ in }
        let text = try String(contentsOf: url, encoding: .utf8)
        #expect(text.contains("width=\"88\" height=\"32\" rx=\"8\" fill=\"#ffffff\"/>"))
        #expect(text.contains("<polyline points=\"20,60 380,150\""))
    }
}
