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
}
