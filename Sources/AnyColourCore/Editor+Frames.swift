import Foundation

/// Frames: titled regions that hold items and take them along.
public extension Editor {
    private static let padding = 24.0
    /// See-through, so that it suits a light and a dark canvas and the paper pattern shows.
    private static let fill = RGBA(r: 0.5, g: 0.5, b: 0.55, a: 0.1)
    private static let lineWidth = 1.5
    /// A frame has to stay big enough to take hold of.
    private static let leastSide = 40.0

    // MARK: Making and removing

    /// Puts a frame on the board and selects it. What it surrounds joins it.
    @discardableResult
    func addFrame(_ box: Rect) -> UUID { addFrame(box, around: [], named: "Frame", fill: Self.fill, ruling: nil) }

    /// The selected items that a frame can be put around: not those in cells, which belong to their table.
    private var framable: [Item] {
        let held = contentsOfHolders(among: selection)
        return selectedItems.filter { board.isEditable($0) && $0.meta.cell == nil && !held.contains($0.id) }
    }

    var canFrameSelection: Bool { !framable.isEmpty }

    /// Puts a frame around the selection, which joins it.
    func frameSelection() {
        let items = framable
        guard let first = items.first else { return }
        var box = items.dropFirst().reduce(first.bounds) { $0.union($1.bounds) }.insetBy(-Self.padding)
        // The titles of frames inside must not run into the edge.
        if items.contains(where: \.isContainer) {
            (box.y, box.height) = (box.y - FrameTitle.room, box.height + FrameTitle.room)
        }
        addFrame(box, around: Set(items.map(\.id)), named: "Frame", fill: Self.fill, ruling: nil)
    }

    @discardableResult
    internal func addFrame(
        _ box: Rect, around members: Set<UUID>, named name: String, fill: RGBA?, ruling: Ruling?
    ) -> UUID {
        var shape = Self.frame(box, titled: "\(name) \(board.items.count(where: \.isContainer) + 1)")
        (shape.fill, shape.ruling) = (fill, ruling)
        var frame = Item(content: .shape(shape), meta: ItemMeta(layer: activeLayer))
        change { board in
            var finder = FrameFinder(board)
            frame.meta.container = finder.home(of: frame)
            board.items.append(frame)
            ContainerLayout.gather(into: frame.id, on: &board)
            for i in board.items.indices where members.contains(board.items[i].id) {
                board.items[i].meta.container = frame.id
            }
            // Just behind what it holds, so that nothing else changes places.
            if let lowest = board.items.firstIndex(where: { $0.meta.container == frame.id }) {
                board.items.insert(board.items.removeLast(), at: lowest)
            }
        }
        selection = [frame.id]
        return frame.id
    }

    /// What a frame is on the board.
    internal static func frame(_ box: Rect, titled title: String) -> Shape {
        var shape = Shape(
            kind: .rectangle,
            frame: Rect(x: box.x, y: box.y, width: max(leastSide, box.width), height: max(leastSide, box.height)),
            fill: fill, stroke: .gray, lineWidth: lineWidth, text: title)
        shape.container = true
        return shape
    }

    /// Takes the selected frames away and leaves what was in them where it is.
    func removeFrames() {
        let going = selectedItems.filter { $0.isContainer && board.isEditable($0) }
        let outer = Dictionary(going.map { ($0.id, $0.meta.container) }) { first, _ in first }
        guard !going.isEmpty else { return }
        change { board in
            // A stranger's file may have frames that hold each other.
            ContainerLayout.settle(&board)
            for i in board.items.indices {
                // Frames being removed may be inside each other.
                while let id = board.items[i].meta.container, let next = outer[id] {
                    board.items[i].meta.container = next
                }
            }
            board.items.removeAll { outer[$0.id] != nil }
        }
        selection.subtract(outer.keys)
    }

    // MARK: The frames being worked with

    /// The selected frames, or else the frames that the selected items are in. Back to front.
    var framesInHand: [Item] {
        let items = selectedItems
        let selected = items.filter(\.isContainer)
        guard selected.isEmpty else { return selected }
        let homes = Set(items.compactMap { (note(of: $0) ?? $0).meta.container })
        return homes.isEmpty ? [] : board.items.filter { homes.contains($0.id) }
    }

    static func inReadingOrder(_ frames: [Item]) -> [Item] {
        TidyLayout.readingRows(frames.map(\.frame)).joined().map { frames[$0] }
    }

    /// Adds a scene for each frame in hand, in reading order.
    func addScenesFromFrames() {
        let chosen = Self.inReadingOrder(framesInHand)
        change { board in
            board.scenes += chosen.map { BoardScene(name: FrameTitle.text(of: $0), rect: $0.frame) }
        }
    }

    /// The frames, and for drawings the notes, that the selection would be in if it were let go now.
    internal var homesOfSelection: Set<UUID> {
        let items = selectedItems.filter { board.isEditable($0) && $0.meta.cell == nil }
        if index.containers.isEmpty, !items.contains(where: \.canBeOnNote) { return [] }
        let notes = NoteFinder(board)
        var finder = FrameFinder(board, frames: frames)
        let homes = items.compactMap { notes.home(of: $0, on: note(of: $0))?.id ?? finder.home(of: $0) }
        return Set(homes).subtracting(selectionWithContents)
    }

    /// What a plain mark in `box` carries, so that marks next to each other in one frame can share an item.
    internal func home(for box: Rect) -> ItemMeta {
        if index.containers.isEmpty { return ItemMeta(layer: activeLayer) }
        var finder = FrameFinder(board, frames: frames)
        let mark = Item(content: .text(TextBox(frame: box)))
        return ItemMeta(layer: activeLayer, container: finder.home(of: mark))
    }

    /// A selected frame stands for what is in it, and a note for what is written on it: resizing it, or giving it a
    /// colour, leaves the contents alone.
    internal func deselectContents() {
        let held = contentsOfHolders(among: selection)
        if !held.isEmpty { selection.subtract(held) }
    }

    /// What is in those of the given items that are frames, and on those that are notes.
    internal func contentsOfHolders(among ids: Set<UUID>) -> Set<UUID> {
        let chosen = Set(frames.map(\.id)).intersection(ids)
        return writing(on: ids).union(chosen.isEmpty ? [] : board.contents(of: chosen))
    }

    /// Every frame, back to front.
    internal var frames: [Item] { index.containers.map { board.items[$0] } }
}
