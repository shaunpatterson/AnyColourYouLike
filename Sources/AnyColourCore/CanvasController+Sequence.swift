import Foundation

/// Asks for a sequence diagram.
public struct SequenceRequest: Identifiable {
    public let id = UUID()
    /// The diagram to change; `nil` for a new one.
    public let known: SequenceOnBoard?
    /// The step that was pointed at, to begin with.
    public let step: UUID?
}

public extension CanvasController {
    /// Asks for a new sequence diagram.
    func askForSequence() {
        guard !isReading else { return }
        editingItem = nil
        sequenceRequest = SequenceRequest(known: nil, step: nil)
    }

    /// Asks how to change the diagram that an item is, or is in. False when it is in none, or may not be changed.
    @discardableResult
    func askForSequence(in id: UUID) -> Bool {
        guard !isReading, let frame = editor.sequenceFrame(of: id), editor.board.isEditable(frame),
            let known = editor.sequence(in: frame.id)
        else { return false }
        editingItem = nil
        sequenceRequest = SequenceRequest(known: known, step: known.step(of: id))
        return true
    }

    /// Puts the diagram asked for on the board, beside the selection or in the middle of `view`, or changes the one
    /// that is there.
    func answer(
        _ request: SequenceRequest, with diagram: SequenceDiagram, _ theme: SequenceTheme, tidied: Bool = false,
        in view: Rect?
    ) {
        if let known = request.known {
            editor.update(known, to: diagram, theme, tidied: tidied)
        } else {
            add(diagram, theme, in: view)
        }
    }

    private func add(_ diagram: SequenceDiagram, _ theme: SequenceTheme, in view: Rect?) {
        guard let size = SequenceMaker.pieces(diagram, theme).first.map({ Item(content: $0.content).frame }) else {
            return
        }
        tool = .select
        editor.insert(diagram, theme, at: clearCorner(for: size, in: view))
    }

    /// The diagram at a point, if that is on one of its parts or between them. What somebody has added is not a part.
    internal func sequence(at p: Point, on found: Item?) -> UUID? {
        if let found { return found.meta.part == nil ? nil : editor.sequenceFrame(of: found.id)?.id }
        return frames.last { $0.sequence != nil && $0.frame.contains(p) }?.id
    }
}
