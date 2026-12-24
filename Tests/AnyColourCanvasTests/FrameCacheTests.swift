import AnyColourCore
import Foundation
import Testing

@testable import AnyColourCanvas

/// The canvas keeps what it has drawn, and frames change what is where and what is over what.
@MainActor
struct FrameCacheTests {
    /// Does something with one item selected.
    private func with(_ id: UUID, _ act: @escaping (Editor) -> Void) -> (Canvas) -> Void {
        { canvas in
            canvas.editor.selection = [id]
            act(canvas.editor)
        }
    }

    @Test func nothingIsLeftBehindWhenFramesChange() async throws {
        let canvas = Canvas(crowded())
        let outer = canvas.editor.addFrame(Rect(x: 20, y: 20, width: 260, height: 200))
        let inner = canvas.editor.addFrame(Rect(x: 60, y: 60, width: 120, height: 110))
        try await canvas.expectNothingStale(after: [
            ("move a frame and what it holds", with(outer) { $0.move(by: Point(x: 25.3, y: 14.2)) }),
            ("resize it", with(outer) { $0.resize(to: Rect(x: 45, y: 34, width: 180, height: 240)) }),
            ("colour the one inside", with(inner) { $0.setColor(.yellow) }),
            ("take it out", with(inner) { $0.move(by: Point(x: 190, y: 90)) }),
            ("put it back", with(inner) { $0.move(by: Point(x: -170, y: -80)) }),
            ("write in a frame", { $0.editor.addStroke(scrawl(100, 130, ink: "marker", width: 12, .blue)) }),
            ("write more", { $0.editor.addStroke(scrawl(110, 140, width: 9, .purple)) }),
            ("raise a frame", with(inner) { $0.bringToFront() }),
            ("lower it", with(inner) { $0.sendToBack() }),
            ("zoom", { $0.frame.viewport.zoom(by: 1.4, at: .zero) }),
            ("move it at the new zoom", with(outer) { $0.move(by: Point(x: -12, y: 9)) }),
            ("tidy it", with(outer) { $0.tidyUp() }),
            ("dark mode", { $0.frame.dark = true }),
            ("remove the inner frame only", with(inner) { $0.removeFrames() }),
            ("delete the outer one", with(outer) { $0.delete() }),
            ("undo", { $0.editor.undo() }),
            ("frame what is selected", { $0.select(0, 1).editor.frameSelection() }),
        ])
    }
}
