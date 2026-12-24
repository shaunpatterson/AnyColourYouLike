import Foundation

/// Asks for the text of a knowledge map.
public struct MapRequest: Identifiable {
    public let id = UUID()
    /// The map to change; an empty one for a new map.
    public let draft: MapDraft
}

public extension CanvasController {
    /// Asks for a new knowledge map.
    func askForMap() {
        guard !isReading else { return }
        editingItem = nil
        mapRequest = MapRequest(draft: MapDraft())
    }

    /// Asks for changes to the text of the map that is selected.
    func askForMapText() {
        let map = editor.knowledgeMap
        guard !isReading, !map.isEmpty else { return }
        editingItem = nil
        mapRequest = MapRequest(draft: MapDraft(map))
    }

    /// Puts what was typed on the board, in the middle of `view` if it is new. What somebody else has moved while
    /// it was typed stays where it is now, and what they deleted comes back if the text has it.
    func answer(
        _ request: MapRequest, with text: KnowledgeText, theme: MapTheme?, biggerHubs: Bool, in view: Rect?
    ) {
        guard !text.isEmpty else { return }
        tool = .select
        let draft = request.draft.isNew ? request.draft : request.draft.refreshed(from: editor.board)
        editor.put(
            draft.result(text, theme: theme, biggerHubs: biggerHubs), from: draft, near: view?.center ?? .zero)
    }
}
