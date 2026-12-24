import Foundation

public extension Editor {
    // MARK: Board

    func rename(_ title: String) { change { $0.title = title } }
    func setBackground(_ color: RGBA) { change { $0.background = color } }
    func setShowsGrid(_ shows: Bool) { change { $0.showsGrid = shows } }

    /// Chooses the canvas pattern and shows it.
    /// `nil` follows the system.
    func setAppearance(_ appearance: BoardAppearance?) { change { $0.appearance = appearance } }

    func setPaper(_ paper: Paper) {
        change { board in
            board.paper = paper == .dots ? nil : paper
            board.showsGrid = true
        }
    }

    func addScene(named name: String, rect: Rect) {
        change { $0.scenes.append(BoardScene(name: name, rect: rect)) }
    }

    func removeScene(_ id: UUID) { change { $0.scenes.removeAll { $0.id == id } } }

    func renameScene(_ id: UUID, to name: String) {
        change { board in
            guard let i = board.scenes.firstIndex(where: { $0.id == id }) else { return }
            board.scenes[i].name = name
        }
    }

    func moveScene(_ id: UUID, by offset: Int) {
        change { board in
            guard let i = board.scenes.firstIndex(where: { $0.id == id }) else { return }
            let scene = board.scenes.remove(at: i)
            board.scenes.insert(scene, at: max(0, min(board.scenes.count, i + offset)))
        }
    }
}
