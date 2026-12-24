import Foundation
import Testing

@testable import AnyColourCore

private func penInHand() -> CanvasController {
    let controller = CanvasController(editor: Editor(board: Board(title: "b")))
    controller.tool = .pen
    return controller
}

private func draw(_ controller: CanvasController) -> (live: Stroke?, kept: Stroke?) {
    controller.pointerDown(at: Point(x: 10, y: 10), time: 5)
    for i in 1...20 { controller.pointerMoved(to: Point(x: 10 + Double(i) * 6, y: 10 + Double(i * i)), time: 5.02) }
    let live = controller.liveStroke
    controller.pointerUp(at: Point(x: 130, y: 410), time: 5.1)
    guard case .ink(let strokes) = controller.editor.board.items.last?.content else { return (live, nil) }
    return (live, strokes.last)
}

@Suite struct PenSetTests {
    @Test(arguments: PenKind.allCases) func eachPenDrawsAsItIsSet(kind: PenKind) throws {
        let controller = penInHand()
        controller.inkType = kind.rawValue
        controller.inkColor = .blue
        controller.inkWidth = 9
        controller.inkOpacity = 0.25
        let stroke = try #require(draw(controller).kept)
        #expect(stroke.inkType == kind.rawValue && stroke.points.allSatisfy { $0.width == 9 })
        #expect(stroke.color == RGBA(r: RGBA.blue.r, g: RGBA.blue.g, b: RGBA.blue.b, a: 0.25))
    }

    /// Grain comes from the seed, so a stroke that changed it would shimmer while drawn and jump when finished.
    @Test(arguments: PenKind.allCases) func theStrokeKeptIsTheOneThatWasShown(kind: PenKind) {
        let controller = penInHand()
        controller.inkType = kind.rawValue
        let (live, kept) = draw(controller)
        #expect(live != nil && live == kept)
    }

    @Test func everyPenRemembersItsOwnSettings() throws {
        let controller = penInHand()
        let untouched = controller.pens
        controller.inkColor = .red
        controller.inkType = PenKind.marker.rawValue
        #expect(controller.inkColor == .yellow)
        (controller.inkWidth, controller.inkOpacity) = (30, 0.5)
        controller.inkType = PenKind.pen.rawValue
        #expect(controller.inkColor == .red && controller.inkOpacity == 1)
        #expect(controller.pens != untouched)

        let saved = try JSONDecoder().decode(PenSet.self, from: JSONEncoder().encode(controller.pens))
        controller.pens = saved
        controller.inkType = PenKind.marker.rawValue
        #expect(controller.inkWidth == 30 && controller.inkOpacity == 0.5)
    }

    @Test func aPenFromANewerVersionStillWrites() throws {
        let controller = penInHand()
        controller.inkType = "com.apple.ink.quill"
        #expect(controller.pens.kind == nil)
        #expect(try #require(draw(controller).kept).inkType == "com.apple.ink.quill")
    }

    /// Settings are read from a file, and ink of an endless opacity could never be saved.
    @Test func inkIsNeverMoreThanOpaque() throws {
        let controller = penInHand()
        controller.inkColor = RGBA(r: 0, g: 0, b: 0, a: 10)
        controller.inkOpacity = 1.7e308
        #expect(try #require(draw(controller).kept).color.a == 1)
    }
}
