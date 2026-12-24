import AnyColourCanvas
import AnyColourCore
import Foundation

extension AppModel {
    private var placesURL: URL { root.appending(path: "places.json") }

    static func places(in root: URL) -> BoardPlaces {
        KeptFile.read(BoardPlaces.self, at: root.appending(path: "places.json")) ?? BoardPlaces()
    }

    /// Shows a board where it was left, or all of it when it has not been here before.
    func enter(_ board: Board, in opened: CanvasController) {
        if let last = places.viewport(for: board, viewWidth: viewSize.width, viewHeight: viewSize.height) {
            opened.viewport = last
        } else if let area = Exporter.contentRect(board) {
            opened.viewport.show(area, viewWidth: viewSize.width, viewHeight: viewSize.height)
            opened.viewport.zoom = min(1, opened.viewport.zoom)
        }
    }

    /// Notes where on the open board they are.
    func rememberPlace() {
        // While presenting, it is the scene that decides.
        guard let controller, let openID, presenting == nil else { return }
        changePlaces { $0.leave(openID, controller.viewport, viewWidth: viewSize.width, viewHeight: viewSize.height) }
    }

    func forgetPlace(on id: UUID) { changePlaces { $0.forget(id) } }

    private func changePlaces(_ body: (inout BoardPlaces) -> Void) {
        let old = places
        body(&places)
        // Not to be found again is no reason to interrupt anyone.
        if places != old { try? JSONEncoder().encode(places).write(to: placesURL, options: .atomic) }
    }
}
