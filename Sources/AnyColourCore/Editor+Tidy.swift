import Foundation

/// What Tidy Up moves as one: an item, a group, or a frame with what is in it.
struct TidyUnit {
    var ids: Set<UUID>
    var box: Rect
    /// Set when it is a single sticky note.
    var note: RGBA?
    var isMovable: Bool
}

/// What tidying applies to.
private struct TidyScope {
    var units: [TidyUnit] = []
    /// The frame whose contents these are, when it is a frame that was selected.
    var frame: Item?

    var movable: [TidyUnit] { units.filter(\.isMovable) }
    var notes: [TidyUnit] { units.filter { $0.isMovable && $0.note != nil } }

    /// Where the tidied units begin: the corner they have now, or the corner of their frame.
    func corner(of units: [TidyUnit]) -> Point {
        if let frame { return Point(x: frame.frame.x + TidyLayout.gap, y: frame.frame.y + TidyLayout.gap) }
        return Point(x: units.map(\.box.x).min() ?? 0, y: units.map(\.box.y).min() ?? 0)
    }
}

public extension Editor {
    /// Whether there are two or more things to tidy: in the selection, or in the frame that is selected.
    var canTidy: Bool { tidyScope.movable.count > 1 }

    var canStackByColor: Bool { tidyScope.notes.count > 1 }

    /// Sets the selection out in a row, a column or a grid, in the order it is read in, evenly spaced. A frame
    /// selected alone has its contents tidied, and grows if they need more room.
    ///
    /// Groups, and frames with their contents, keep together. Lines follow what they are attached to; loose ones
    /// stay. Locked items stay too, and nothing is put on top of them.
    func tidyUp() {
        let scope = tidyScope
        let units = scope.movable
        guard units.count > 1 else { return }
        let corners = TidyLayout.grid(
            units.map(\.box), from: scope.corner(of: units),
            around: scope.units.filter { !$0.isMovable }.map(\.box))
        move(Array(zip(units, corners)), in: scope.frame)
    }

    /// Stacks sticky notes in a column for each colour, in the order the colours and the notes are read in.
    /// Everything else stays, and nothing is put on top of it.
    func stackByColor() {
        let scope = tidyScope
        let notes = scope.notes
        guard notes.count > 1 else { return }
        var order: [[Int]] = []
        var columns: [Int: [TidyUnit]] = [:]
        for i in TidyLayout.readingRows(notes.map(\.box)).joined() {
            let key = notes[i].note.map(Self.key) ?? []
            columns[order.firstIndex(of: key) ?? order.count, default: []].append(notes[i])
            if !order.contains(key) { order.append(key) }
        }
        let groups = order.indices.map { column -> [TidyUnit] in
            let alike = columns[column] ?? []
            return TidyLayout.readingRows(alike.map(\.box)).joined().map { alike[$0] }
        }
        let corners = TidyLayout.columns(
            groups.map { $0.map(\.box) }, from: scope.corner(of: notes),
            around: scope.units.filter { !$0.isMovable || $0.note == nil }.map(\.box))
        move(Array(zip(groups.joined(), corners.joined())), in: scope.frame)
    }

    /// Colours that look the same, though one may have been through a colour picker.
    private static func key(_ color: RGBA) -> [Int] {
        [color.r, color.g, color.b, color.a].map { $0.isFinite ? Int((min(max($0, -8), 8) * 255).rounded()) : 0 }
    }

    private func move(_ places: [(unit: TidyUnit, corner: Point)], in frame: Item?) {
        change(Self.placing(places, in: frame))
    }

    /// Moves units so that their corners are where they should be, and gives the frame they are in room for them.
    internal static func placing(
        _ places: [(unit: TidyUnit, corner: Point)], in frame: Item?
    ) -> (inout Board) -> Void {
        var shifts: [UUID: Point] = [:]
        var room = frame?.frame
        for (unit, corner) in places {
            let shift = corner - Point(x: unit.box.x, y: unit.box.y)
            // Adding a hair's breadth each time would never settle.
            if shift.distance(to: .zero) > 1e-6 { for id in unit.ids { shifts[id] = shift } }
            if let now = room {
                let far = Point(
                    x: max(now.maxX, corner.x + unit.box.width + TidyLayout.gap),
                    y: max(now.maxY, corner.y + unit.box.height + TidyLayout.gap))
                room = Rect(Point(x: now.x, y: now.y), far)
            }
        }
        return { [shifts, room] board in
            for i in board.items.indices {
                let item = board.items[i]
                if let shift = shifts[item.id] { board.items[i].frame = item.frame.offsetBy(shift) }
                if item.id == frame?.id, let room, room != item.frame { board.items[i].frame = room }
            }
        }
    }

    private var tidyScope: TidyScope {
        let selected = selectedItems
        var scope = TidyScope()
        var items = selected
        if selected.count == 1, let frame = selected.first, frame.isContainer {
            guard board.isEditable(frame) else { return scope }
            scope.frame = frame
            items = board.visibleItems.filter { $0.meta.container == frame.id }
        } else {
            let held = board.contents(of: Set(selected.filter(\.isContainer).map(\.id)))
            items = selected.filter { !held.contains($0.id) }
        }
        var groups: Set<UUID> = []
        scope.units = items.compactMap { item in
            guard item.meta.cell == nil else { return nil }
            guard let group = item.group else { return item.isConnector ? nil : unit([item]) }
            return groups.insert(group).inserted ? unit(board.items.filter { $0.group == group }) : nil
        }
        return scope
    }

    internal func unit(_ items: [Item]) -> TidyUnit {
        let boxes = items.map { TidyLayout.room(for: $0, $0.bounds) }
        var note: RGBA?
        if items.count == 1, case .sticky(let sticky) = items[0].content { note = sticky.color }
        return TidyUnit(
            ids: Set(items.map(\.id)), box: boxes.dropFirst().reduce(boxes[0]) { $0.union($1) }, note: note,
            isMovable: items.allSatisfy(board.isEditable))
    }
}
