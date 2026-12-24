import Foundation

/// What a press picks. Writing on a note is part of the note, until somebody asks for the writing itself.
extension CanvasController {
    /// What is at `p`, with a note standing for what is written on it.
    func whole(at p: Point) -> Item? { item(at: p).map { editor.note(of: $0) ?? $0 } }

    /// What a press at `p` takes hold of: a note rather than what is written on it, but writing that has been picked
    /// stays in hand. `writing` is what a second tap on the same note picks instead.
    func pick(at p: Point) -> (item: Item, writing: UUID?)? {
        guard let found = item(at: p) else { return nil }
        guard let note = editor.note(of: found), !editor.selection.contains(found.id) else { return (found, nil) }
        let isInHand = editor.selection.contains(note.id) && (editor.selection.count == 1 || note.group != nil)
        return (note, isInHand ? found.id : nil)
    }

    /// The pointer has lifted, and if that was a tap, it was the second on the same writing.
    func pickTappedWriting(at view: Point) {
        guard let tappedWriting, view.distance(to: downPoint) <= Self.tapSlop else { return }
        editor.selection = [tappedWriting]
    }

    public func doubleClick(at view: Point) {
        if tapWord(at: view) { return }
        let p = viewport.toBoard(view)
        // The first click has ticked it, which is all that is wanted.
        if checkBox(at: p) != nil { return }
        let target = item(at: p)
        if cover(at: p) == nil, let diagram = sequence(at: p, on: target) {
            if askForSequence(in: target?.id ?? diagram) { editor.select(diagram) }
            return
        }
        guard let found = target, !found.locked else {
            create(.text(TextBox(frame: textFrame(at: p))), edit: true)
            return
        }
        // Two taps have opened a cover and closed it again. This is how to pick it up, to change or delete it.
        if let cover = cover(at: p) {
            editor.select(cover.id)
            return
        }
        editor.select(found.id)
        pickCell(at: p)
        open(found)
    }

    /// Opens an item for typing, or a card that stands for something else.
    func open(_ item: Item) {
        if item.meta.part != nil, askForSequence(in: item.id) { return }
        switch item.content {
        case .shape(let shape) where shape.plot != nil: askForGraph(in: item.id)
        case .shape, .sticky, .text, .link, .connector, .table: if !isReading { editingItem = item.id }
        case .file, .board: activatedItem = item.id
        case .ink, .picture: break
        }
    }
}
