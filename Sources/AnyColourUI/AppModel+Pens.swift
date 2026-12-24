import AnyColourCore
import Foundation
import Observation

extension AppModel {
    private var pensURL: URL { root.appending(path: "pens.json") }

    private var favoritePensURL: URL { root.appending(path: "favoritePens.json") }

    static func favoritePens(in root: URL) -> FavoritePens {
        KeptFile.read(FavoritePens.self, at: root.appending(path: "favoritePens.json")) ?? FavoritePens()
    }

    func changeFavoritePens(_ body: (inout FavoritePens) -> Void) {
        var next = favoritePens
        body(&next)
        do {
            try JSONEncoder().encode(next).write(to: favoritePensURL, options: .atomic)
            favoritePens = next
        } catch {
            self.error = "Could not save your favorite pens."
        }
    }

    func savedPens() -> PenSet { KeptFile.read(PenSet.self, at: pensURL) ?? PenSet() }

    /// Keeps the pens as they are set, for as long as this board is open.
    func rememberPens(of controller: CanvasController) {
        withObservationTracking {
            _ = controller.pens
        } onChange: { [weak self, id = ObjectIdentifier(controller)] in
            Task { @MainActor in
                guard let self, let controller = self.controller, ObjectIdentifier(controller) == id else { return }
                // A pen that cannot be remembered still draws, and is no reason to interrupt anyone.
                try? JSONEncoder().encode(controller.pens).write(to: self.pensURL, options: .atomic)
                self.rememberPens(of: controller)
            }
        }
    }
}
