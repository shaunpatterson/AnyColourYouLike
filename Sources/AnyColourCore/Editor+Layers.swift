import Foundation

public extension Editor {
    /// Adds a layer on top and makes new items go to it.
    @discardableResult
    func addLayer(named name: String) -> UUID {
        let layer = Layer(name: name)
        change { $0.layers.append(layer) }
        activeLayer = layer.id
        return layer.id
    }

    /// The layer's items stay on the board, on the base layer.
    func removeLayer(_ id: UUID) {
        change { board in
            board.layers.removeAll { $0.id == id }
            for i in board.items.indices where board.items[i].meta.layer == id { board.items[i].meta.layer = nil }
        }
        if activeLayer == id { activeLayer = nil }
    }

    private func edit(layer id: UUID, _ body: (inout Layer) -> Void) {
        change { board in
            guard let i = board.layers.firstIndex(where: { $0.id == id }) else { return }
            body(&board.layers[i])
        }
        // Nothing hidden or locked stays selected.
        selection = selection.filter { id in item(id).map(board.isEditable) ?? false }
    }

    func renameLayer(_ id: UUID, to name: String) { edit(layer: id) { $0.name = name } }
    func setLayer(_ id: UUID, hidden: Bool) { edit(layer: id) { $0.hidden = hidden } }
    func setLayer(_ id: UUID, locked: Bool) { edit(layer: id) { $0.locked = locked } }

    func moveSelection(toLayer id: UUID?) {
        let moving = selectionWithContents
        change { board in
            for i in board.items.indices
            where moving.contains(board.items[i].id) && board.isEditable(board.items[i]) {
                board.items[i].meta.layer = id
            }
        }
        selection = selection.filter { id in item(id).map(board.isEditable) ?? false }
    }
}
