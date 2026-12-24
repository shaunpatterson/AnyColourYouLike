import Foundation

/// Writing on sticky notes, which goes wherever its note does.
public extension Editor {
    /// The note that a drawing is written on.
    func note(of item: Item) -> Item? {
        guard item.canBeOnNote, let id = item.meta.container, let holder = self.item(id), holder.isNote
        else { return nil }
        return holder
    }

    /// The drawings on those of the given items that are notes.
    internal func writing(on ids: Set<UUID>) -> Set<UUID> {
        if index.heldInk.isEmpty || ids.isEmpty { return [] }
        return Set(
            index.heldInk.lazy.map { self.board.items[$0] }.filter { drawing in
                drawing.meta.container.map(ids.contains) == true && self.note(of: drawing) != nil
            }
            .map(\.id))
    }

    /// Adds a stroke drawn on a note to what is written there, as low in the stack as looks the same.
    internal func write(_ stroke: Stroke, on note: Item, _ groupingLimit: Int) {
        guard let base = index.position(of: note.id) else { return }
        var item = Item(content: .ink([stroke]), meta: ItemMeta(layer: activeLayer))
        item.join(note, on: board)
        let last = index.heldInk.last { $0 > base && board.items[$0].meta.container == note.id }
        let place = max(base, last ?? base, index.positions(near: item.extent).last ?? base)
        change { board in
            if let last, last == place, !board.items[last].locked, board.items[last].group == nil,
                board.items[last].meta == item.meta, case .ink(let strokes) = board.items[last].content,
                strokes.count < groupingLimit
            {
                board.items[last].content = .ink(strokes + [stroke])
            } else {
                board.items.insert(item, at: place + 1)
            }
        }
    }

    // MARK: By command

    /// The one note that is selected, and the selected drawings that are not on it yet.
    private var attachable: (note: Item, drawings: Set<UUID>)? {
        let items = selectedItems
        let notes = items.filter(\.isNote)
        let drawings = items.filter {
            $0.isInk && $0.meta.cell == nil && $0.meta.container != notes.first?.id && board.isEditable($0)
        }
        return notes.count == 1 && !drawings.isEmpty ? (notes[0], Set(drawings.map(\.id))) : nil
    }

    var canAttachToNote: Bool { attachable != nil }

    /// Makes the selected drawings writing on the selected note, wherever they are. They leave their group, which the
    /// note leaves too when nothing else is in it.
    func attachToNote() {
        guard let (note, drawings) = attachable else { return }
        let isAlone =
            note.group == nil
            || !board.items.contains { $0.group == note.group && $0.id != note.id && !drawings.contains($0.id) }
        change { board in
            for i in board.items.indices where drawings.contains(board.items[i].id) {
                board.items[i].join(note, on: board)
            }
            if isAlone, board.isEditable(note), let i = board.items.firstIndex(where: { $0.id == note.id }) {
                board.items[i].group = nil
            }
            NoteLayout.sink(drawings, on: &board)
        }
        deselectContents()
    }

    /// The selected writing, and that on selected notes.
    private var detachable: Set<UUID> {
        let written = writing(on: selection).union(selectedItems.filter { note(of: $0) != nil }.map(\.id))
        return written.filter { item($0).map(board.isEditable) == true }
    }

    var canDetachFromNote: Bool { !detachable.isEmpty }

    /// Leaves the writing where it is and selects it, no longer on its note.
    func detachFromNote() {
        let drawings = detachable
        guard !drawings.isEmpty else { return }
        change { board in
            var finder = FrameFinder(board)
            for i in board.items.indices where drawings.contains(board.items[i].id) {
                board.items[i].leaveHolder()
                board.items[i].meta.container = finder.home(of: board.items[i])
            }
        }
        if !isReadOnly { selection = drawings }
    }
}
