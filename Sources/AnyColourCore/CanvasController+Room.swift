import Foundation

/// A drag with Make Room.
struct RoomDrag {
    let start: Point
    var plan: RoomPlan
    /// How far things have been moved.
    var shift = 0.0
    /// Whether the pointer has gone far enough to tell which way.
    var isUnderWay = false
}

/// Make Room: things beyond a line move apart from the rest, or back again.
public extension CanvasController {
    /// How far one press of a button or a key moves things, in board units.
    private static let roomStep = 2 * Board.gridSpacing
    /// The line goes to things at least this far on, or it would hardly seem to move along an uneven row.
    private static let leastLineStep = RoomPlan.clearance

    /// What would move, or what is being moved, as it is now.
    var roomPlan: RoomPlan? {
        if case .room(let room) = drag { return room.plan.moved(by: room.shift) }
        guard let line = roomLine else { return nil }
        let revision = editor.revision
        if let known = knownRoom, known.revision == revision, known.plan.line == line { return known.plan }
        let plan = RoomPlan(editor.board, editor.index, line)
        knownRoom = (revision, plan)
        return plan
    }

    /// How far the drag that is going on has moved things.
    var roomShift: Double { if case .room(let room) = drag { room.shift } else { 0 } }

    /// The page that the line is on.
    var roomPage: Item? { roomLine?.page.flatMap(editor.item) }

    /// The place on the line to keep in sight.
    var roomFocus: Rect? { roomLine.map { Rect($0.place, $0.place) } }

    // MARK: Placing the line

    /// Puts the line in the middle of `view`, unless it is somewhere already.
    func placeRoomLine(in view: Rect?) {
        guard tool == .room, roomLine == nil else { return }
        let middle = view?.center ?? .zero
        setRoomLine(RoomLine(place: middle, way: .down, page: editor.board.page(at: middle)?.id))
    }

    /// Puts the line just before what is selected.
    internal func placeRoomLine(before box: Rect) {
        let first = editor.selectedItems.first
        let place = Point(x: box.midX, y: box.minY - RoomPlan.clearance / 2)
        setRoomLine(RoomLine(place: place, way: .down, page: first.flatMap(editor.board.page(around:))?.id))
    }

    func turnRoomLine(_ way: RoomLine.Way) {
        guard !isDragging, var line = roomLine, line.way != way else { return }
        line.way = way
        setRoomLine(line)
    }

    /// Moves the line to just before the next thing, or the one before. `false` when there is none.
    @discardableResult
    func stepRoomLine(forward: Bool) -> Bool {
        guard !isDragging, var line = roomLine else { return false }
        let stops = RoomPlan(editor.board, editor.index, line).stops
        let next =
            forward
            ? stops.first { $0 >= line.position + Self.leastLineStep }
            : stops.last { $0 <= line.position - Self.leastLineStep }
        guard let stop = next else { return false }
        line.place += line.way.shift(stop - line.position)
        setRoomLine(line)
        return true
    }

    internal func setRoomLine(_ line: RoomLine?) { (roomLine, roomStop) = (line, nil) }

    // MARK: Without a pointer

    /// Moves things one step away from the rest, or back. One step to undo.
    func makeRoom(closing: Bool) { makeRoom(by: closing ? -Self.roomStep : Self.roomStep) }

    private func makeRoom(by distance: Double) {
        guard !isDragging, let plan = roomPlan, !plan.isEmpty else { return }
        let (shift, stop) = plan.limited(distance)
        roomStop = stop
        guard shift != 0 else { return }
        editor.endTransaction()
        editor.carryOut(plan, by: shift)
        // The same things go on moving until the line is put elsewhere, even when they have come past others.
        let next = plan.moved(by: shift)
        (knownRoom, roomLine) = ((editor.revision, next), next.line)
    }

    /// Arrows move the line, or turn it. With Shift they move things, and with Option a little.
    internal func pressRoom(_ key: CanvasKey, in view: Rect?) -> Bool {
        placeRoomLine(in: view)
        guard !isDragging, let line = roomLine else { return false }
        switch key {
        case .arrow(let direction, let shift, let option):
            let way: RoomLine.Way = direction == .up || direction == .down ? .down : .right
            let isForward = direction == .down || direction == .right
            if way != line.way {
                turnRoomLine(way)
            } else if shift || option {
                let step = shift ? Self.roomStep : 1
                makeRoom(by: isForward ? step : -step)
            } else {
                stepRoomLine(forward: isForward)
            }
            return true
        case .enter:
            tool = .select
            return true
        case .delete, .follow: return false
        }
    }

    // MARK: With a pointer

    internal func beginRoom(at p: Point) {
        let line = RoomLine(place: p, way: roomLine?.way ?? .down, page: editor.board.page(at: p)?.id)
        setRoomLine(line)
        drag = .room(RoomDrag(start: p, plan: RoomPlan(editor.board, editor.index, line)))
    }

    /// The first way the pointer goes decides which way things move. Back where it began it can choose again.
    internal func dragRoom(_ room: RoomDrag, to p: Point) {
        // Undone in the middle.
        if room.shift != 0, editor.transaction == nil {
            drag = nil
            return
        }
        var room = room
        let way = p - room.start
        if way.distance(to: .zero) * viewport.zoom <= 2 * Self.tapSlop {
            move(&room, to: 0)
            room.isUnderWay = false
        } else {
            if !room.isUnderWay { turn(&room, abs(way.x) > abs(way.y) ? .right : .down) }
            room.isUnderWay = true
            let distance = room.plan.line.way.along(way)
            move(&room, to: snapsToGrid ? snap(distance) : distance)
        }
        drag = .room(room)
    }

    private func turn(_ room: inout RoomDrag, _ way: RoomLine.Way) {
        guard way != room.plan.line.way else { return }
        var line = room.plan.line
        line.way = way
        setRoomLine(line)
        room.plan = RoomPlan(editor.board, editor.index, line)
    }

    private func move(_ room: inout RoomDrag, to distance: Double) {
        guard !room.plan.isEmpty else { return }
        let (shift, stop) = room.plan.limited(distance)
        if stop != roomStop { roomStop = stop }
        guard shift != room.shift else { return }
        editor.beginTransaction()
        editor.carryOut(room.plan, by: shift - room.shift)
        room.shift = shift
    }

    internal func finishRoom(_ room: RoomDrag) {
        if room.shift == 0 {
            // There and back again is no change, whatever rounding has made of it.
            editor.rollBack()
        } else {
            roomLine = room.plan.moved(by: room.shift).line
        }
    }
}

private extension Item {
    /// Whether it is a frame that is a sheet of paper, which has a size of its own.
    var isPage: Bool {
        guard sequence == nil, let page = Page(self) else { return false }
        return page.paper != nil || page.ruling != nil
    }
}

private extension Board {
    /// The page in front at a point of the board.
    func page(at p: Point) -> Item? { items.last { $0.isPage && $0.frame.contains(p) && isVisible($0) } }

    /// The nearest page that holds an item.
    func page(around item: Item) -> Item? {
        var next = item.container
        var seen: Set<UUID> = []
        while let id = next, seen.insert(id).inserted, let holder = items.first(where: { $0.id == id }) {
            if holder.isPage { return holder }
            next = holder.container
        }
        return nil
    }
}
