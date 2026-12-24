import Foundation
import Testing

@testable import AnyColourCore

struct EraserTests {
    /// Thirteen points from 0 to 120.
    private func line(_ y: Double, ink: String = "pen", mask: Stroke.Mask? = nil) -> Stroke {
        Stroke(
            inkType: "com.apple.ink.\(ink)", color: .black, createdAt: 0, mask: mask, randomSeed: 1,
            points: (0...12).map {
                StrokePoint(
                    x: Double($0) * 10, y: y, timeOffset: 0, width: 4, height: 4, opacity: 1, force: 1, azimuth: 0,
                    altitude: 1, secondaryScale: 1, threshold: 0)
            })
    }

    private func controller(_ strokes: Stroke...) -> CanvasController {
        let controller = CanvasController(
            editor: Editor(board: Board(title: "t", items: strokes.map { Item(content: .ink([$0])) })))
        controller.tool = .eraser
        return controller
    }

    @Test func aQuickMovementSkipsNothing() {
        // The pointer is seen above the lines and then below them, and never on one.
        let c = controller(line(100), line(200), line(300))
        c.pointerDown(at: Point(x: 50, y: 20), time: 0)
        c.pointerMoved(to: Point(x: 60, y: 260), time: 0.01)
        c.pointerUp(at: Point(x: 60, y: 260), time: 0.02)
        #expect(c.editor.board.items.count == 1)
        c.editor.undo()
        #expect(c.editor.board.items.count == 3, "all in one step")
    }

    @Test func onlyTheHighlighterGoesWhenAsked() {
        let c = controller(line(100), line(100, ink: "marker"))
        c.eraser.onlyMarker = true
        c.pointerDown(at: Point(x: 50, y: 100), time: 0)
        c.pointerUp(at: Point(x: 50, y: 100), time: 0.1)
        #expect(sharedInks(c.editor.board) == ["com.apple.ink.pen"])
    }

    @Test func withPartsTheCutterDecidesWhatIsLeft() {
        let c = controller(line(100))
        var seen: [Double] = []
        let marks = Marks()
        c.strokeCutter = { stroke, mark in
            marks.note(mark.radius)
            var rest = stroke
            rest.points.removeLast()
            return rest
        }
        c.eraser.takesParts = true
        c.eraser.width = .large
        c.viewport.zoom = 2
        c.pointerDown(at: Point(x: 100, y: 200), time: 0)
        #expect(c.eraserSpot == Rect(x: 36, y: 86, width: 28, height: 28))
        c.pointerUp(at: Point(x: 100, y: 200), time: 0.1)
        seen = marks.all
        #expect(seen == [14] && c.eraserSpot == nil && c.editor.board.items.count == 1)
    }

    @Test func whatWasRubbedOutCannotBePicked() {
        // Only the part to the right of 60 is left.
        let mask = Stroke.Mask(
            evenOdd: false,
            elements: [.move(x: 60, y: 90), .line(x: 200, y: 90), .line(x: 200, y: 110), .line(x: 60, y: 110), .close])
        let cut = line(100, mask: mask)
        #expect(cut.isVisible && cut.isHit(at: Point(x: 100, y: 100), tolerance: 2))
        #expect(!cut.isHit(at: Point(x: 20, y: 100), tolerance: 2))
        var gone = cut
        gone.mask?.elements = [.move(x: 500, y: 500), .line(x: 600, y: 500), .line(x: 600, y: 600), .close]
        #expect(!gone.isVisible)
    }

    @Test func anEnlargedLineIsTakenByItsEdge() {
        var large = line(0)
        large.transform = .init(a: 0, b: 10, c: -10, d: 0, tx: 0, ty: 0)
        #expect(large.isHit(at: Point(x: 18, y: 600), tolerance: 1), "it is 40 wide")
        #expect(!large.isHit(at: Point(x: 23, y: 600), tolerance: 1))
    }

    /// A quick line has its points far apart, and close up the eraser is small.
    @Test func whatIsLeftBetweenPointsFarApartIsFound() {
        func box(_ from: Double, _ to: Double) -> Stroke.Mask {
            .init(
                evenOdd: false,
                elements: [
                    .move(x: from, y: 0), .line(x: to, y: 0), .line(x: to, y: 200), .line(x: from, y: 200), .close,
                ])
        }
        var quick = line(100, mask: box(0, 200))
        quick.points = [quick.points[0], quick.points[12]]
        #expect(quick.isHit(at: Point(x: 45, y: 100), tolerance: 1))
        quick.mask = box(40, 50)
        #expect(quick.isVisible && quick.isHit(at: Point(x: 45, y: 100), tolerance: 1))
        #expect(!quick.isHit(at: Point(x: 75, y: 100), tolerance: 1))
    }

    @Test func aHoleIsNotPartOfAnEvenOddMask() {
        func square(_ from: Double, _ to: Double) -> [PathElement] {
            [.move(x: from, y: from), .line(x: to, y: from), .line(x: to, y: to), .line(x: from, y: to), .close]
        }
        let mask = Stroke.Mask(evenOdd: true, elements: square(0, 100) + square(40, 60))
        #expect(mask.contains(Point(x: 20, y: 20)) && !mask.contains(Point(x: 50, y: 50)))
        #expect(!mask.contains(Point(x: 120, y: 50)))
        // The same outlines, wound the same way, are filled all through by the other rule.
        #expect(Stroke.Mask(evenOdd: false, elements: mask.elements).contains(Point(x: 50, y: 50)))
    }

    @Test func settingsAreKeptWithThePensAndDamagedOnesDoNotLoseThem() throws {
        var pens = PenSet()
        pens.inkType = PenKind.crayon.rawValue
        pens.eraser = Eraser()
        pens.eraser?.takesParts = true
        let data = try JSONEncoder().encode(pens)
        #expect(try JSONDecoder().decode(PenSet.self, from: data) == pens)
        let odd = String(bytes: data, encoding: .utf8)?.replacingOccurrences(
            of: "\"width\":24", with: "\"width\":\"huge\"")
        let read = try JSONDecoder().decode(PenSet.self, from: Data(try #require(odd).utf8))
        #expect(read == pens)
    }
}

private final class Marks: @unchecked Sendable {
    private(set) var all: [Double] = []
    func note(_ radius: Double) { all.append(radius) }
}

private func sharedInks(_ board: Board) -> [String] {
    board.items.flatMap { item -> [String] in
        guard case .ink(let strokes) = item.content else { return [] }
        return strokes.map(\.inkType)
    }
}
