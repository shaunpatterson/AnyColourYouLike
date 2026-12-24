import Foundation

public extension Editor {
    /// The frame of the diagram that an item is in, or is.
    func sequenceFrame(of id: UUID) -> Item? {
        guard let item = item(id) else { return nil }
        if item.sequence != nil { return item }
        return item.meta.container.flatMap(self.item).flatMap { $0.sequence == nil ? nil : $0 }
    }

    /// The one diagram that all that is selected belongs to.
    var selectedSequence: Item? {
        let frames = selectedItems.map { sequenceFrame(of: $0.id) }
        guard let first = frames.first, let frame = first, frames.allSatisfy({ $0?.id == frame.id }) else { return nil }
        return frame
    }

    func sequence(in frame: UUID) -> SequenceOnBoard? {
        item(frame).flatMap { SequenceOnBoard($0, among: board.items) }
    }

    /// Puts a diagram on the board with the corner of its frame at `corner`, as one undo step, and selects it.
    @discardableResult
    func insert(_ diagram: SequenceDiagram, _ theme: SequenceTheme, at corner: Point) -> UUID? {
        guard !isReadOnly, !diagram.isEmpty else { return nil }
        let items = diagram.tidied.items(theme).map { item in
            var next = item
            next.frame = next.frame.offsetBy(corner)
            next.meta.layer = activeLayer
            return next
        }
        change { $0.items.append(contentsOf: items) }
        guard let frame = items.first?.id else { return nil }
        selection = [frame]
        return frame
    }

    /// Changes a diagram that is on the board, as one undo step. What was done to it by hand stays, unless it is to be
    /// `tidied`: then every part is as the builder makes it. Whatever else somebody has put in the frame stays too, and
    /// moves along with the part nearest to it.
    func update(
        _ known: SequenceOnBoard, to diagram: SequenceDiagram, _ theme: SequenceTheme, tidied: Bool = false
    ) {
        guard let frame = item(known.frame), board.isEditable(frame), !diagram.isEmpty,
            var here = SequenceOnBoard(frame, among: board.items)
        else { return }
        var next = diagram.tidied
        if here.source == known.source {
            here.adoptPlaces(of: known)
        } else {
            // Somebody else has changed it meanwhile.
            next.adoptSteps(of: here.diagram)
        }
        let update = SequenceUpdate(here, to: next, theme, isTidied: tidied)
        change { update.apply(to: &$0) }
        selection = [frame.id]
    }
}
