import AnyColourCore
import Foundation

public extension AppModel {
    /// The area covered by the visible items, or `nil` for an empty board.
    var contentBounds: Rect? {
        let items = editor?.board.visibleItems ?? []
        guard let first = items.first else { return nil }
        return items.dropFirst().reduce(first.bounds) { $0.union($1.bounds) }
    }

    /// Moves the view so that `point` is in the middle, keeping the zoom.
    func centre(on point: Point) {
        guard let zoom = controller?.viewport.zoom else { return }
        controller?.viewport.origin = Point(
            x: point.x - viewSize.width / 2 / zoom, y: point.y - viewSize.height / 2 / zoom)
    }

    // MARK: Library housekeeping

    /// Replaces a board's tags with the words in `text`.
    func setTags(_ id: UUID, from text: String) async {
        await attempt { try await library.setTags(id, [text]) }
    }

    func emptyRecentlyDeleted() async {
        for info in await library.boards(deleted: true) { await deletePermanently(info.id) }
    }

    /// Fits the selection to the view.
    func zoomToSelection() {
        if let area = editor?.selectionFrame { show(area.insetBy(-40)) }
    }
}
