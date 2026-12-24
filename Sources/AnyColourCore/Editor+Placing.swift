import Foundation

/// Putting things in frames without dragging them there.
public extension Editor {
    /// The row that goes along when this one is moved to a frame: its group, if it is in one.
    private func whole(_ id: UUID) -> UUID {
        guard let group = outline.item(id)?.group, outline.row(group)?.kind == .group else { return id }
        return group
    }

    /// The frames that the row could be moved to, in reading order.
    func frames(for id: UUID) -> [UUID] {
        let list = outline
        guard !isReadOnly, let row = list.row(whole(id)), row.kind != .line, unit(ofRow: row.id)?.isMovable == true
        else { return [] }
        let own = Set(list.rows[list.branch(of: row.id)].map(\.id))
        return list.rows.filter { frame in
            frame.kind == .frame && frame.id != row.parent && !own.contains(frame.id)
                && list.item(frame.id).map(board.isEditable) == true
        }
        .map(\.id)
    }

    /// Whether the row is in a frame, or a table, that it could be taken out of.
    func canTakeOut(_ id: UUID) -> Bool {
        guard !isReadOnly, let row = outline.row(whole(id)), row.parent != nil, row.kind != .line
        else { return false }
        return unit(ofRow: row.id)?.isMovable == true
    }

    /// Puts a row, with all that is in it, after what is in a frame, which grows if it has to. `nil` takes the row out
    /// of every frame and puts it beside the outermost.
    func move(_ id: UUID, toFrame frame: UUID?) {
        let row = whole(id)
        guard let moving = unit(ofRow: row), frame.map(frames(for: row).contains) ?? canTakeOut(row) else { return }
        let target = frame.flatMap(item)
        let place =
            target.map { spot(for: moving.box, in: $0, besides: row) } ?? clearCorner(beside: row, for: moving.box)
        let body = Self.placing([(unit: moving, corner: place)], in: target)
        change { board in
            body(&board)
            for i in board.items.indices where moving.ids.contains(board.items[i].id) {
                (board.items[i].meta.container, board.items[i].meta.cell) = (frame, nil)
            }
        }
    }

    /// Adds something to a frame, after what is there, or else at the first free place to the right of `start`.
    /// Only the size of the content's own frame counts.
    internal func insert(_ content: Item.Content, inFrame frame: UUID?, from start: Point) -> UUID {
        var item = Item(content: content, meta: ItemMeta(layer: activeLayer))
        let size = Rect(start, start).union(
            Rect(x: start.x, y: start.y, width: item.frame.width, height: item.frame.height))
        let target = frame.flatMap(self.item)
        let corner = target.map { spot(for: size, in: $0, besides: nil) } ?? clearCorner(for: size, besides: nil)
        item.frame = Rect(x: corner.x, y: corner.y, width: size.width, height: size.height)
        change { board in
            if let target, let i = board.items.firstIndex(where: { $0.id == target.id }) {
                board.items[i].frame = Self.room(in: target.frame, for: item.frame)
            }
            board.items.append(item)
        }
        if !isReadOnly { selection = [item.id] }
        return item.id
    }

    // MARK: Free places

    private static func room(in frame: Rect, for box: Rect) -> Rect {
        let far = Point(
            x: max(frame.maxX, box.maxX + TidyLayout.gap), y: max(frame.maxY, box.maxY + TidyLayout.gap))
        return Rect(Point(x: frame.x, y: frame.y), far)
    }

    private func boxes(in parent: UUID?, besides id: UUID?) -> [Rect] {
        outline.siblings(in: parent).filter { $0 != id }.compactMap { unit(ofRow: $0)?.box }
    }

    /// Where something as big as `box` comes last in a frame: at the end of the last row, or else below it. If the
    /// frame must grow, then in the direction that keeps it off its neighbours.
    private func spot(for box: Rect, in frame: Item, besides id: UUID?) -> Point {
        let (gap, area) = (TidyLayout.gap, frame.frame)
        let held = boxes(in: frame.id, besides: id)
        guard let row = TidyLayout.readingRows(held).last else { return Point(x: area.x + gap, y: area.y + gap) }
        func place(_ corner: Point) -> Rect { Rect(x: corner.x, y: corner.y, width: box.width, height: box.height) }
        let beside = place(
            Point(x: (row.map { held[$0].maxX }.max() ?? 0) + gap, y: row.map { held[$0].minY }.min() ?? 0))
        let below = place(Point(x: area.x + gap, y: (held.map(\.maxY).max() ?? 0) + gap))
        let isFree = !held.contains { $0.intersects(beside) }
        if isFree, beside.maxX + gap <= area.maxX { return Point(x: beside.x, y: beside.y) }
        let neighbours = boxes(in: outline.row(frame.id)?.parent, besides: frame.id)
        func isInTheWay(_ box: Rect) -> Bool {
            neighbours.contains { $0.intersects(Self.room(in: area, for: box)) && !$0.intersects(area) }
        }
        let goesBeside = isFree && isInTheWay(below) && !isInTheWay(beside)
        return goesBeside ? Point(x: beside.x, y: beside.y) : Point(x: below.x, y: below.y)
    }

    /// A free place beside the outermost thing the row is in.
    private func clearCorner(beside id: UUID, for box: Rect) -> Point {
        let around = outermost(id).flatMap(unit(ofRow:))?.box ?? box
        let start = Rect(
            x: around.maxX + TidyLayout.gap, y: around.y, width: box.width, height: box.height)
        return clearCorner(for: start, besides: id)
    }

    /// The row at the top that holds this one.
    internal func outermost(_ id: UUID) -> UUID? {
        var row = outline.row(id)
        while let parent = row?.parent { row = outline.row(parent) }
        return row?.id
    }

    /// The corner of the first place to the right where `box` lies on nothing.
    internal func clearCorner(for box: Rect, besides id: UUID?) -> Point {
        var spot = box
        // From the left, so moving past one never lands on an earlier one.
        for other in boxes(in: nil, besides: id).sorted(by: { $0.minX < $1.minX })
        where spot.insetBy(-TidyLayout.gap / 2).intersects(other) {
            spot.x = other.maxX + TidyLayout.gap
        }
        return Point(x: spot.x, y: spot.y)
    }
}
