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

    /// Replaces a board's tags with the words in `text`.
    func setTags(_ id: UUID, from text: String) async {
        await attempt { try await library.setTags(id, [text]) }
    }

    func emptyRecentlyDeleted() async {
        for info in await library.boards(deleted: true) { await deletePermanently(info.id) }
    }

    func createFolder(named name: String) async {
        var parent: UUID?
        if case .folder(let id) = filter { parent = id }
        await attempt { try await library.createFolder(name: name, parent: parent) }
    }

    func renameFolder(_ id: UUID, to name: String) async {
        await attempt { try await library.renameFolder(id, to: name) }
    }

    func deleteFolder(_ id: UUID) async {
        if filter == .folder(id) { filter = .all }
        await attempt { try await library.deleteFolder(id) }
    }

    /// Fits the selection to the view.
    func zoomToSelection() {
        if let area = editor?.selectionFrame { show(area.insetBy(-40)) }
    }
}
