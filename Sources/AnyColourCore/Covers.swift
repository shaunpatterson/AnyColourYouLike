import Foundation

public extension Item {
    /// Whether it can be made a cover: something with a surface to hide things behind.
    var canCover: Bool {
        switch content {
        case .shape: !isContainer
        case .sticky: true
        default: false
        }
    }

    /// Whether it hides what is under it until it is tapped.
    ///
    /// Only the look of the board: what is under a cover is in the file for anyone to read.
    var isCover: Bool { meta.cover == true && canCover }

    /// A cover that hides nothing just now: an outline, so that it can be found and closed again.
    internal var opened: Item {
        var outline = Shape(kind: .rectangle, frame: frame)
        if case .shape(let shape) = content { outline = shape }
        if case .sticky(let note) = content { outline.fill = note.color }
        (outline.stroke, outline.fill) = (outline.fill ?? .gray, nil)
        (outline.lineWidth, outline.dash, outline.shadow, outline.text, outline.graph) = (2, .dashed, nil, "", nil)
        var item = self
        item.content = .shape(outline)
        item.meta.opacity = nil
        return item
    }
}

public extension Board {
    /// Whether any page of a PDF is at least partly under a cover.
    var hasCoveredPages: Bool {
        items.indices.contains { i in
            guard case .picture(let picture) = items[i].content, picture.page != nil else { return false }
            return items[(i + 1)...].contains { $0.isCover && $0.bounds.overlaps(items[i].bounds) }
        }
    }

    /// The board without its covers and anything they hide even part of, for files that can hold no half items. A note
    /// and what is written on it are one.
    var withoutCovered: Self {
        let under = Set(
            items.indices.filter { i in
                !items[i].isCover && !items[i].isContainer
                    && items[(i + 1)...].contains { $0.isCover && $0.bounds.overlaps(items[i].bounds) }
            })
        return without(under, takingNotes: true)
    }

    /// The board as if it had no covers, nor anything written on them.
    var withoutCovers: Self { without(Set(items.indices.filter { items[$0].isCover }), takingNotes: false) }

    /// `takingNotes` says whether a note goes when some of its writing does.
    private func without(_ places: Set<Int>, takingNotes: Bool) -> Self {
        if places.isEmpty { return self }
        var going = places
        let writing = writing
        for i in items.indices {
            guard let own = writing[items[i].id] else { continue }
            if takingNotes, !items[i].isCover, !going.isDisjoint(with: own) { going.insert(i) }
            if going.contains(i) { going.formUnion(own) }
        }
        var next = self
        next.items = items.indices.filter { !going.contains($0) }.map { items[$0] }
        return next
    }

    var hasCovers: Bool { items.contains(where: \.isCover) }

    /// The covers on show, in reading order.
    var covers: [Item] {
        visibleItems.filter(\.isCover).sorted { ($0.bounds.minY, $0.bounds.minX) < ($1.bounds.minY, $1.bounds.minX) }
    }
}

public extension Editor {
    /// How far a cover reaches beyond what it hides.
    private static let coverMargin = 6.0
    private static let coverFill = RGBA(r: 0.42, g: 0.45, b: 0.5)

    /// Puts one cover over everything selected, and selects it.
    func coverSelection() {
        guard let frame = selectionFrame else { return }
        let area = writing(on: selection).compactMap(item).reduce(frame) { $0.union($1.bounds) }
        let box = area.insetBy(-Self.coverMargin)
        beginTransaction()
        let id = insert(.shape(Shape(kind: .roundedRectangle, frame: box, fill: Self.coverFill, stroke: nil)))
        updateSelected { if $0.id == id { $0.meta.cover = true } }
        endTransaction()
    }

    /// Whether the selected shapes and notes are covers; `nil` when none can be.
    var selectionCovers: [Bool] { selectedItems.filter(\.canCover).map(\.isCover) }

    /// Makes the selected shapes and notes covers, or ordinary again. A cover nobody could see through before stays as
    /// it looks; anything else is filled in, since it would hide nothing.
    func setCover(_ on: Bool) {
        updateSelected { item in
            guard item.canCover else { return }
            item.meta.cover = on ? true : nil
            guard on else { return }
            item.meta.opacity = nil
            if case .shape(var shape) = item.content {
                var fill = shape.fill ?? Self.coverFill
                fill.a = 1
                shape.fill = fill
                item.content = .shape(shape)
            }
        }
    }
}

public extension CanvasController {
    /// Whether this cover is open here. What is open is each person's own, and is not kept.
    func isOpen(_ cover: Item) -> Bool { openCovers.contains(cover.id) }

    func toggleCover(_ id: UUID) {
        if openCovers.remove(id) == nil { openCovers.insert(id) }
    }

    func openAllCovers() { openCovers = Set(editor.board.covers.map(\.id)) }
    func closeAllCovers() { openCovers = [] }

    /// The first cover, in reading order, that still hides something. In `area`, if only part of the board is on show.
    func nextCover(in area: Rect?) -> Item? {
        editor.board.covers.first { cover in !isOpen(cover) && area.map(cover.bounds.intersects) ?? true }
    }

    /// Open covers as they are drawn. What is written on one would be in the way of what it has shown.
    var openedCovers: [Item] {
        let open = openCovers.compactMap { id in editor.item(id).flatMap { $0.isCover ? $0 : nil } }
        let writing = editor.writing(on: Set(open.map(\.id))).compactMap(editor.item)
        return open.map(\.opened)
            + writing.map { drawing in
                var blank = drawing
                blank.content = .ink([])
                return blank
            }
    }

    /// How much of an item is behind covers that are closed.
    enum Hiding: Equatable, Sendable { case nothing, part, all }

    /// Tells how much of an item is hidden, for those who cannot see it.
    var hiding: (Item) -> Hiding {
        let index = editor.index
        let closed = editor.board.covers.filter { !isOpen($0) }
            .compactMap { cover in index.position(of: cover.id).map { (place: $0, box: cover.bounds) } }
        let writing = closed.isEmpty ? [:] : editor.board.writing
        func hiding(at place: Int) -> Hiding {
            let box = index.bounds[place]
            let above = closed.filter { $0.place > place && $0.box.overlaps(box) }
            if above.contains(where: { $0.box.contains(box) }) { return .all }
            return above.isEmpty ? .nothing : .part
        }
        return { item in
            guard !closed.isEmpty, !item.isContainer, let place = index.position(of: item.id) else { return .nothing }
            // A note says what is written on it, and what is hidden of that must not be said either.
            let own = hiding(at: place)
            return (writing[item.id] ?? []).allSatisfy { hiding(at: $0) == own } ? own : .part
        }
    }

    /// The board as a list, without the words that covers hide.
    var outline: BoardOutline {
        var list = editor.outline
        if editor.board.hasCovers {
            let hides = hiding
            list.hidden = Set(editor.board.items.lazy.filter { hides($0) != .nothing }.map(\.id))
        }
        return list
    }

    /// Spoken by VoiceOver for the canvas, and read by the UI tests. It gives away nothing a cover hides.
    var summary: String {
        let hides = hiding
        let items = editor.board.items
        let count = items.count == 1 ? "1 item" : "\(items.count) items"
        let text = items.filter { !$0.text.isEmpty && hides($0) == .nothing }.map(\.text)
        return text.isEmpty ? count : "\(count): \(text.joined(separator: ", "))"
    }

    /// The cover on top at a point of the board, open or closed.
    internal func cover(at p: Point) -> Item? {
        guard let item = whole(at: p), item.isCover else { return nil }
        return item
    }

    internal func dragFromCover(_ start: Point, to p: Point) {
        guard start.distance(to: p) * viewport.zoom > Self.tapSlop else { return }
        // A locked cover is not taken hold of, and then nothing is being dragged.
        drag = nil
        select(at: start, extending: false)
        pointerMoved(to: viewport.toView(p), time: lastMoveTime)
    }

    /// The pointer has lifted from something that a tap switches, or with a tool that does nothing else to items.
    internal func tap(at view: Point) {
        if case .tick(let box, _) = drag {
            editor.toggleCheck(line: box.line, of: box.item)
            return
        }
        if case .passage(_, canTap: false) = drag { return }
        // That was to scroll, or a miss.
        if isMarkingScale { return }
        guard view.distance(to: downPoint) <= Self.tapSlop, !tapWord(at: view),
            let item = whole(at: viewport.toBoard(view))
        else { return }
        if item.isCover {
            toggleCover(item.id)
        } else if isReading {
            // One tap opens what takes two while editing.
            switch item.content {
            case .file, .board, .link: activatedItem = item.id
            default: if item.quoted != nil { activatedItem = item.id }
            }
        }
    }
}

private extension Rect {
    func contains(_ o: Self) -> Bool { minX <= o.minX && minY <= o.minY && maxX >= o.maxX && maxY >= o.maxY }
    /// Touching edges hide nothing.
    func overlaps(_ o: Self) -> Bool { minX < o.maxX && o.minX < maxX && minY < o.maxY && o.minY < maxY }
}
