import AnyColourCore
import Foundation
import Observation

extension AppModel {
    private var pensURL: URL { root.appending(path: "pens.json") }

    func savedPens() -> PenSet {
        guard let data = try? Data(contentsOf: pensURL), let pens = try? JSONDecoder().decode(PenSet.self, from: data)
        else { return PenSet() }
        return pens
    }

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
