import Foundation

extension Editor {
    private static let noteSide = 200.0
    /// A note with more to say grows wider before it grows any taller than this many times its width.
    private static let tallest = 1.5
    private static let widest = 800.0

    /// Adds a sticky note for each text, in rows from left to right around `centre`, as one undo step, and selects
    /// them. With `besideOthers` they go to the right of whatever is there. Returns where they are.
    @discardableResult
    package func insertNotes(
        _ texts: [String], _ styles: InsertStyles, around centre: Point, besideOthers: Bool
    ) -> Rect? {
        guard !isReadOnly, !texts.isEmpty else { return nil }
        let notes = texts.map { Self.note($0, styles) }
        let sizes = notes.map(\.frame)
        let corners = TidyLayout.grid(sizes, in: Array(sizes.indices), from: .zero, around: [])
        let area = zip(sizes, corners).reduce(Rect(.zero, .zero)) { area, next in
            area.union(next.0.offsetBy(next.1))
        }
        var corner = centre - area.center
        if besideOthers { corner = clearCorner(for: area.offsetBy(corner), besides: nil) }
        let items = zip(notes, corners).map { note, place in
            var item = Item(content: .sticky(note), meta: ItemMeta(layer: activeLayer))
            item.frame = note.frame.offsetBy(corner + place)
            return item
        }
        change { $0.items.append(contentsOf: items) }
        selection = Set(items.map(\.id))
        return area.offsetBy(corner)
    }

    /// A note at the origin that is large enough for the words.
    private static func note(_ text: String, _ styles: InsertStyles) -> Sticky {
        var note = styles.sticky(frame: Rect(x: 0, y: 0, width: noteSide, height: noteSide))
        note.text = text
        while true {
            let (width, room) = (note.frame.width, Table.textHeight(text, note.textStyle, width: note.frame.width))
            note.frame.height = max(noteSide, room)
            if room <= width * tallest || width >= widest { return note }
            note.frame.width += noteSide / 2
        }
    }
}
