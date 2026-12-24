import AnyColourCore
import Foundation

public extension AppModel {
    /// The area covered by the visible items, or `nil` for an empty board.
    var contentBounds: Rect? {
        let boxes = editor?.visibleBounds ?? []
        return boxes.first.map { first in boxes.dropFirst().reduce(first) { $0.union($1) } }
    }

    /// Moves the view so that `point` is in the middle, keeping the zoom.
    func centre(on point: Point) {
        guard let zoom = controller?.viewport.zoom else { return }
        controller?.viewport.origin = Point(
            x: point.x - viewSize.width / 2 / zoom, y: point.y - viewSize.height / 2 / zoom)
    }

    // MARK: Library housekeeping

    /// Fits the selection to the view.
    func zoomToSelection() {
        if let area = editor?.selectionFrame { show(area.insetBy(-40)) }
    }
}
