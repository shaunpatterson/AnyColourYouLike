import AnyColourCore
import CoreGraphics
import Foundation
import Testing

@testable import AnyColourCanvas

/// Notes with writing on them, as they are seen.
@MainActor
struct NoteDrawingTests {
    private let canvas = Canvas(Board(title: "t"))
    private let note: UUID

    init() {
        canvas.frame.viewport.zoom = 1
        note = canvas.editor.insert(.sticky(Sticky(frame: Rect(x: 20, y: 20, width: 140, height: 140))))
        canvas.editor.insert(.sticky(Sticky(frame: Rect(x: 180, y: 90, width: 100, height: 100), color: .green)))
        canvas.editor.addStroke(scrawl(40, 60))
        canvas.editor.addStroke(scrawl(40, 100, ink: "marker", width: 10, .blue))
    }

    private func with(_ act: @escaping (Editor) -> Void) -> (Canvas) -> Void {
        { [note] canvas in
            canvas.editor.selection = [note]
            act(canvas.editor)
        }
    }

    @Test func nothingIsLeftBehindWhenANoteTakesItsWritingAlong() async throws {
        #expect(canvas.editor.board.items.count == 3)
        try await canvas.expectNothingStale(after: [
            ("move", with { $0.move(by: Point(x: 33.5, y: 21.25)) }),
            ("resize by the top left corner", with { $0.resize(to: Rect(x: 10, y: 5, width: 200, height: 180)) }),
            ("turn", with { $0.rotate(by: 0.4) }),
            ("write on the turned note", { $0.editor.addStroke(scrawl(70, 130, width: 4, .red)) }),
            ("lay it over the other", with { $0.bringToFront() }),
            ("and under it", with { $0.sendToBack() }),
            ("copy it", with { $0.duplicate() }),
            ("undo", { $0.editor.undo() }),
            ("delete it", with { $0.delete() }),
            ("undo that", { $0.editor.undo() }),
        ])
    }

    @Test func aMovedNoteLooksTheSameSomewhereElse() throws {
        canvas.editor.setShowsGrid(false)
        canvas.editor.selection = Set(canvas.editor.board.items.filter { $0.isNote && $0.id != note }.map(\.id))
        canvas.editor.delete()
        let before = try canvas.draw()
        canvas.editor.selection = [note]
        canvas.editor.beginTransaction()
        for _ in 0..<10 { canvas.editor.move(by: Point(x: 3.7, y: 1.3)) }
        canvas.editor.endTransaction()
        #expect(try difference(canvas.draw(), before) > 0)
        // The view goes after it.
        canvas.frame.viewport.pan(by: Point(x: -37, y: -13))
        #expect(try difference(canvas.drawAfresh(), before) == 0)
    }

    @Test func writingOnAnOpenCoverIsOutOfTheWay() async throws {
        canvas.editor.selection = [note]
        canvas.editor.setCover(true)
        let controller = CanvasController(editor: canvas.editor)
        func ink(_ bytes: [UInt8]) -> Int {
            stride(from: 0, to: bytes.count, by: 4).count { bytes[$0] < 60 && bytes[$0 + 1] < 60 && bytes[$0 + 2] < 60 }
        }
        #expect(try ink(canvas.draw()) > 100)
        try await canvas.expectNothingStale(after: [
            (
                "open",
                { canvas in
                    controller.openAllCovers()
                    canvas.frame.extras = controller.openedCovers
                }
            )
        ])
        #expect(try ink(canvas.draw()) == 0)
    }
}
