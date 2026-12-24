import AnyColourCore
import CoreGraphics
import Foundation
import Testing

@testable import AnyColourCanvas

private let area = CGRect(x: 0, y: 0, width: 160, height: 120)

/// How dark each pixel is, from 0 for white, row by row from the top.
@MainActor
private func darkness(_ draw: (CGContext) -> Void) throws -> [[Double]] {
    let (width, height) = (Int(area.width), Int(area.height))
    let context = try #require(
        CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width,
            space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue))
    context.setFillColor(CGColor(gray: 1, alpha: 1))
    context.fill(area)
    draw(context)
    let data = try #require(context.data).assumingMemoryBound(to: UInt8.self)
    return (0..<height).map { y in (0..<width).map { x in 1 - Double(data[y * width + x]) / 255 } }
}

/// The stroke as it looks on a board, drawn with the pointer.
@MainActor
private func onBoard(_ kind: PenKind, width: Double, opacity: Double = 1) throws -> (ink: [[Double]], stroke: Stroke) {
    let controller = CanvasController(editor: Editor(board: Board(title: "b", showsGrid: false)))
    controller.tool = .pen
    controller.scratchesToErase = false
    controller.inkType = kind.rawValue
    (controller.inkColor, controller.inkWidth, controller.inkOpacity) = (.black, width, opacity)
    controller.pointerDown(at: Point(x: 45, y: 60), time: 0)
    for i in 1...14 { controller.pointerMoved(to: Point(x: 45 + Double(i) * 5, y: 60), time: Double(i) / 60) }
    controller.pointerUp(at: Point(x: 115, y: 60), time: 0.3)
    let ink = try darkness { context in
        context.translateBy(x: 0, y: area.height)
        context.scaleBy(x: 1, y: -1)
        BoardRenderer().draw(
            controller.editor.board, visible: Rect(x: 0, y: 0, width: area.width, height: area.height), in: context)
    }
    guard case .ink(let strokes) = controller.editor.board.items[0].content else {
        throw CocoaError(.featureUnsupported)
    }
    return (ink, strokes[0])
}

private func total(_ ink: [[Double]]) -> Double { ink.joined().reduce(0, +) }

@MainActor
@Suite struct PenInkTests {
    @Test(arguments: PenKind.allCases) func thickInkIsNotCutOffAtItsEdges(kind: PenKind) throws {
        let (board, stroke) = try onBoard(kind, width: 20)
        let whole = try darkness { context in
            guard let image = InkRenderer.image(InkRenderer.drawing([stroke]), in: area, scale: 1) else { return }
            context.draw(image, in: area)
        }
        #expect(total(whole) > 200)
        #expect(abs(total(board) - total(whole)) < 0.02 * total(whole))
    }

    @Test(arguments: PenKind.allCases) func theThinnestLineShowsAndOpacityLightensIt(kind: PenKind) throws {
        #expect(try onBoard(kind, width: kind.widths.lowerBound).ink.joined().contains { $0 > 0.15 })
        let solid = total(try onBoard(kind, width: 12).ink)
        let faint = total(try onBoard(kind, width: 12, opacity: 0.4).ink)
        let faintest = total(try onBoard(kind, width: 12, opacity: 0.1).ink)
        #expect(faint < 0.85 * solid && faintest < 0.6 * faint && faintest > 0, "\(solid) \(faint) \(faintest)")
    }

    @Test func thePensDoNotLookAlike() throws {
        let looks = try PenKind.allCases.filter { $0 != .monoline }.map { try onBoard($0, width: 12).ink }
        for (i, a) in looks.enumerated() {
            for b in looks.dropFirst(i + 1) {
                let difference = zip(a.joined(), b.joined()).reduce(0) { $0 + abs($1.0 - $1.1) }
                #expect(difference > 0.05 * total(a))
            }
        }
    }

    /// A damaged file can hold a line millions of points long, which PencilKit would lay down dab by dab until memory
    /// runs out.
    @Test(arguments: PenKind.allCases) func aLineAcrossTheWholeWorldIsStillDrawn(kind: PenKind) throws {
        let points = [0.0, 1e9].map { x in
            StrokePoint(
                x: x, y: 60, timeOffset: 0, width: 20, height: 20, opacity: 1, force: 1, azimuth: 0, altitude: 1,
                secondaryScale: 1, threshold: 0)
        }
        let line = Stroke(inkType: kind.rawValue, color: .black, createdAt: 0, randomSeed: 1, points: points)
        let ink = try darkness { context in
            guard let image = InkRenderer.image(InkRenderer.drawing([line]), in: area, scale: 1) else { return }
            context.draw(image, in: area)
        }
        #expect(total(ink) > 200)
        #expect(line.inkType == kind.rawValue)
    }
}
