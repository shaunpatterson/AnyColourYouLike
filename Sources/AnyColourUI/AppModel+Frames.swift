import AnyColourCanvas
import AnyColourCore
import Foundation

public extension AppModel {
    // MARK: Frames

    /// Fits the frames in hand to the view, with their titles.
    func zoomToFrames() {
        guard let editor, let area = editor.board.excerpt(of: editor.framesInHand)?.area else { return }
        show(area.insetBy(-40))
    }

    /// The frames in hand and what is in them, one page each.
    func framePDF() -> Data? { exportFrames { board, _ in try Exporter.pdf(board, images: images) } }

    /// The frames in hand and what is in them, and nothing that lies outside or over them.
    func framePNG() -> Data? { exportFrames { try Exporter.png($0, rect: $1, images: images) } }

    private func exportFrames(_ render: (Board, Rect) throws -> Data) -> Data? {
        guard let editor, let (board, area) = editor.board.excerpt(of: editor.framesInHand) else {
            error = "Select a frame first."
            return nil
        }
        do { return try render(board, area) } catch {
            self.error = "The frame could not be exported."
            return nil
        }
    }
}
