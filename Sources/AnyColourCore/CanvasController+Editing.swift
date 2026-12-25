import Foundation

extension CanvasController {
    // MARK: Rotation and line ends

    /// Distance in view points from the selection to its rotation handle.
    private static let rotationReach = 28.0
    /// Rotation settles on multiples of 15 degrees when this close.
    private static let angleStep = Double.pi / 12
    private static let angleSlop = Double.pi / 90
    private static let laserLength = 40

    /// The selected line, when it is the only thing selected. Its ends are dragged directly.
    public var singleLine: (id: UUID, line: Connector)? {
        guard editor.selection.count == 1, let item = editor.selectedItems.first, !item.locked,
            case .connector(let line) = item.content
        else { return nil }
        return (item.id, line)
    }

    /// Where the rotation handle sits, in view coordinates.
    public var rotationHandle: Point? {
        guard singleLine == nil, editor.selectedItems.contains(where: { !$0.locked && !$0.isContainer }),
            let frame = editor.selectionFrame
        else { return nil }
        let top = viewport.toView(Point(x: frame.midX, y: frame.minY))
        return Point(x: top.x, y: top.y - Self.rotationReach)
    }

    private func beginAdjusting(at view: Point) -> Bool {
        if let handle = rotationHandle, handle.distance(to: view) <= Self.handleSlop,
            let pivot = editor.selectionFrame?.center
        {
            editor.beginTransaction()
            drag = .rotate(pivot: pivot, last: angle(of: viewport.toBoard(view), around: pivot))
            return true
        }
        guard let (id, line) = singleLine else { return false }
        for (end, isStart) in [(line.start, true), (line.end, false)]
        where viewport.toView(end.point).distance(to: view) <= Self.handleSlop {
            editor.beginTransaction()
            drag = .end(connector: id, isStart: isStart)
            return true
        }
        return false
    }

    private func angle(of p: Point, around pivot: Point) -> Double { atan2(p.y - pivot.y, p.x - pivot.x) }

    /// Continues a drag that reshapes something: rotation, a line end, or a new item.
    func adjust(to p: Point) {
        if case .rotate(let pivot, let last) = drag {
            turn(to: p, around: pivot, from: last)
        } else if case .end(let id, let isStart) = drag {
            moveEnd(of: id, isStart: isStart, to: p)
        } else if case .link(let link) = drag {
            dragLink(link, to: p)
        } else if case .create(let start) = drag {
            marquee = Rect(start, constrained(snapped(p), from: start))
        } else if case .lasso(let points) = drag {
            extendLasso(points, to: p)
        } else if case .tick(_, let start) = drag {
            dragFromCheckBox(start, to: p)
        } else if case .cover(_, let start) = drag {
            dragFromCover(start, to: p)
        } else if case .passage(let anchor, _) = drag {
            pickWords(from: anchor, to: p)
        } else {
            adjustBoard(to: p)
        }
    }

    /// Continues a drag that is about no item in particular.
    private func adjustBoard(to p: Point) {
        if case .room(let room) = drag {
            dragRoom(room, to: p)
        } else if case .geometry(let held) = drag {
            dragGeometry(held, to: p)
        } else if case .mark(let held) = drag {
            dragMark(held, to: p)
        } else if case .laser = drag {
            laserTrail = Array((laserTrail + [p]).suffix(Self.laserLength))
        }
    }

    func finishAdjusting(at view: Point) {
        if case .link(let link) = drag {
            finishLink(link, at: view)
        } else if case .room(let room) = drag {
            finishRoom(room)
        } else if case .geometry(let held) = drag {
            finishGeometry(held)
        }
    }

    static func settled(_ angle: Double) -> Double {
        let nearest = (angle / angleStep).rounded() * angleStep
        return abs(angle - nearest) < angleSlop ? nearest : angle
    }

    func turn(to p: Point, around pivot: Point, from last: Double) {
        let next = Self.settled(angle(of: p, around: pivot))
        editor.rotate(by: next - last, around: pivot)
        drag = .rotate(pivot: pivot, last: next)
    }

    /// Moves one end of a line, attaching it to whatever item it is dropped on.
    func moveEnd(of id: UUID, isStart: Bool, to p: Point) {
        let target = attachable(at: p)
        editor.update(id) { content in
            guard case .connector(var line) = content else { return }
            let other = isStart ? line.end.item : line.start.item
            var end = isStart ? line.start : line.end
            end.point = p
            end.item = target == other ? nil : target
            if isStart { line.start = end } else { line.end = end }
            content = .connector(line)
        }
    }

    // MARK: Selection

    func beginSelection(at p: Point, extending: Bool) {
        if beginAdjusting(at: viewport.toView(p)) || beginLink(at: viewport.toView(p)) { return }
        if let handle = handle(at: viewport.toView(p)), let frame = handleFrame,
            editor.selectedItems.contains(where: { !$0.locked })
        {
            editor.beginTransaction()
            drag = .resize(handle, frame: frame, angle: selectionRotation)
        } else if !extending, let box = checkBox(at: p) {
            drag = .tick(box, start: p)
        } else if !extending, let cover = cover(at: p) {
            drag = .cover(cover.id, start: p)
        } else {
            select(at: p, extending: extending)
        }
    }

    /// Selects and takes hold of what is at `p`, or starts a selection box.
    func select(at p: Point, extending: Bool) {
        if let (item, writing) = pick(at: p) {
            tappedWriting = extending ? nil : writing
            if extending {
                editor.select(item.id, extending: true)
            } else if !editor.selection.contains(item.id) {
                editor.select(item.id)
            }
            if let frame = editor.selectionFrame, editor.selection.contains(item.id), !item.locked {
                editor.beginTransaction()
                drag = .move(start: p, frame: frame)
            }
        } else {
            editor.selection = []
            drag = .marquee(start: p)
        }
    }

    func move(from start: Point, to p: Point, original: Rect) {
        guard let current = editor.selectionFrame else { return }
        var target = original.offsetBy(constrained(p - start))
        guides = (nil, nil)
        if snapsToGrid, editor.board.paper == .hexagons {
            // A token belongs in the middle of its cell.
            target = target.offsetBy(
                HexGrid(spacing: editor.board.gridSpacing).center(nearest: target.center) - target.center)
        } else if snapsToGrid {
            target.x = snap(target.x)
            target.y = snap(target.y)
        } else if snapsToItems {
            alignToNeighbours(&target)
        }
        editor.move(by: Point(x: target.x - current.x, y: target.y - current.y))
    }

    /// Snaps edges and centres of the moving box to those of other items.
    func alignToNeighbours(_ target: inout Rect) {
        let limit = Self.hitSlop / viewport.zoom
        var best = (x: limit, y: limit)
        var shift = Point.zero
        var found: (x: Double?, y: Double?) = (nil, nil)
        let box = target
        // What a frame holds moves with it, and would hold it back.
        var moving = editor.index.positions(of: editor.selectionWithContents, in: editor.board.items)[...]
        for (i, other) in editor.index.bounds.enumerated() {
            if i == moving.first {
                moving.removeFirst()
                continue
            }
            // Too far away on both axes for any edge or centre to be close.
            if box.isApart(from: other, by: limit) { continue }
            for a in [other.minX, other.midX, other.maxX] {
                for b in [box.minX, box.midX, box.maxX] where abs(a - b) < best.x {
                    best.x = abs(a - b)
                    shift.x = a - b
                    found.x = a
                }
            }
            for a in [other.minY, other.midY, other.maxY] {
                for b in [box.minY, box.midY, box.maxY] where abs(a - b) < best.y {
                    best.y = abs(a - b)
                    shift.y = a - b
                    found.y = a
                }
            }
        }
        guides = found
        target = target.offsetBy(shift)
    }

    func snap(_ v: Double) -> Double { (v / editor.board.gridSpacing).rounded() * editor.board.gridSpacing }

    func snapped(_ p: Point) -> Point { snapsToGrid ? Point(x: snap(p.x), y: snap(p.y)) : p }

    func extendLasso(_ points: [Point], to p: Point) {
        let loop = points + [p]
        drag = .lasso(loop)
        lassoPath = loop
        editor.select(inside: loop)
    }

    /// Abandons what the system took the touch from, say to zoom: nothing is ticked, split or left selected.
    public func cancelTouch() {
        tappedWriting = nil
        if case .tick = drag { drag = nil }
        if case .link = drag { (drag, linkPreview) = (nil, []) }
        guard case .lasso = drag else { return }
        drag = nil
        lassoPath = []
        editor.selection = []
    }

    /// Remembers which cell of the selected table is under `p`.
    func pickCell(at p: Point) {
        guard editor.selection.count == 1, let item = editor.selectedItems.first, case .table(let table) = item.content
        else { return }
        editingCell = table.cell(at: p.rotated(by: -item.rotation, around: item.frame.center))
    }

    // MARK: Creation

    /// A blank note of the same look to the right of `note`, past anything already there, ready for typing.
    public func addNote(beside note: Sticky) {
        var next = note
        next.text = ""
        repeat {
            // A file may give a note any width, and one that took the step back would never get past anything.
            next.frame.x += max(0, note.frame.width) + Board.gridSpacing
        } while editor.board.visibleItems.contains { item in
            // A frame has room for more notes.
            !item.isContainer && item.bounds.intersects(next.frame.insetBy(1))
        }
        create(.sticky(next), edit: true)
    }

    static let shapeSize = Rect(x: 0, y: 0, width: 160, height: 120)
    static let stickySize = Rect(x: 0, y: 0, width: 200, height: 200)

    func textFrame(at p: Point) -> Rect { Rect(x: p.x, y: p.y, width: 220, height: 44) }

    @discardableResult
    func create(_ content: Item.Content, edit: Bool) -> UUID {
        tool = .select
        let id = editor.insert(content)
        if edit { editingItem = id }
        return id
    }

    func create(from start: Point, to end: Point) {
        let dragged = start.distance(to: end) * viewport.zoom > Self.tapSlop
        func frame(_ size: Rect) -> Rect {
            dragged ? Rect(start, end) : size.offsetBy(start - size.center)
        }
        switch tool {
        case .shape(let kind): create(.shape(styles.shape(kind, frame: frame(Self.shapeSize))), edit: false)
        case .sticky: create(.sticky(styles.sticky(frame: frame(Self.stickySize))), edit: true)
        case .text:
            create(.text(styles.text(frame: dragged ? Rect(start, end) : textFrame(at: start))), edit: true)
        case .frame:
            tool = .select
            editor.addFrame(frame(Self.containerSize))
        case .select, .hand, .pen, .eraser, .connector, .lasso, .laser, .room: break
        }
    }

    /// On a map a line goes from place to place, not from the edge of the map.
    func attachable(at p: Point) -> UUID? {
        whole(at: p).flatMap { $0.takesLines && Ground($0) == nil ? $0.id : nil }
    }

    func connect(_ start: Point, item: UUID?, to end: Point, arrow: Bool) {
        guard start.distance(to: end) * viewport.zoom > Self.tapSlop else { return }
        let under = self.item(at: end)
        let target = attachable(at: end)
        let connector = styles.connector(
            from: .init(item: item, point: start),
            to: .init(item: target == item ? nil : target, point: end, arrow: arrow), color: inkColor)
        let line = create(.connector(connector), edit: false)
        if let item, under == nil { connectedItemOffer = ConnectedItemOffer(id: line, source: item) }
    }
}
