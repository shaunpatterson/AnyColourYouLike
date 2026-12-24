import AnyColourCore
import CoreGraphics
import Foundation
import Testing

@testable import AnyColourCanvas

@MainActor
struct CoverDrawingTests {
    /// A red answer, which may be under a gray cover.
    private func board(covered: Bool) -> Board {
        let box = Rect(x: 60, y: 60, width: 60, height: 60)
        let editor = Editor(board: Board(title: ""))
        editor.insert(.shape(Shape(kind: .rectangle, frame: box, fill: .red, stroke: nil)))
        if covered { editor.coverSelection() }
        editor.selection = []
        return editor.board
    }

    /// Whether anything as red as the answer is on show.
    private func showsRed(_ bytes: [UInt8]) -> Bool {
        stride(from: 0, to: bytes.count, by: 4).contains { bytes[$0 + 2] > 200 && bytes[$0 + 1] < 90 }
    }

    @Test func aClosedCoverHidesAndAnOpenOneShowsWhatIsUnderIt() async throws {
        let canvas = Canvas(board(covered: true))
        #expect(try showsRed(Canvas(board(covered: false)).draw()))
        #expect(try !showsRed(canvas.draw()))
        let controller = CanvasController(editor: canvas.editor)
        try await canvas.expectNothingStale(after: [
            (
                "opening the cover",
                { canvas in
                    controller.openAllCovers()
                    canvas.frame.extras = controller.openedCovers
                }
            )
        ])
        #expect(try showsRed(canvas.draw()))
        try await canvas.expectNothingStale(after: [("closing it", { $0.frame.extras = [] })])
        #expect(try !showsRed(canvas.draw()))
    }
}
