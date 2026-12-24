import Foundation

public extension Editor {
    // MARK: Arrange

    /// Frames and tables take what they hold along.
    func move(by delta: Point) {
        let moving = selectionWithContents
        updateSelected { item in
            if case .connector(var c) = item.content {
                // Dragging a connector detaches an end unless what it points at moves too.
                if let id = c.start.item, !moving.contains(id) { c.start.item = nil }
                if let id = c.end.item, !moving.contains(id) { c.end.item = nil }
                item.content = .connector(c)
            }
            // Likewise, an item leaves its cell unless the table moves too.
            if delta != .zero, let cell = item.meta.cell, !moving.contains(cell.table) { item.meta.cell = nil }
            item.frame = item.frame.offsetBy(delta)
        }
    }

    /// Scales the selection so that its bounding box becomes `target`.
    func resize(to target: Rect) {
        guard let source = selectionFrame, target.width > 0, target.height > 0 else { return }
        updateSelected { item in
            let f = item.frame
            let a = source.map(Point(x: f.minX, y: f.minY), to: target)
            let b = source.map(Point(x: f.maxX, y: f.maxY), to: target)
            item.frame = Rect(a, b)
        }
    }

    /// Sets the unrotated frame of every selected item.
    func setFrame(_ frame: Rect) {
        guard frame.width > 0, frame.height > 0 else { return }
        updateSelected { $0.frame = frame }
    }

    func matchSize() {
        // A level line has no height to give to the others.
        guard let reference = selectedItems.last?.frame, reference.width > 0, reference.height > 0 else { return }
        updateSelected { item in
            item.frame = Rect(x: item.frame.x, y: item.frame.y, width: reference.width, height: reference.height)
        }
    }

    func align(_ alignment: Alignment) {
        guard let box = selectionFrame, selection.count > 1 else { return }
        updateSelected { item in
            let old = item.bounds
            var f = old
            switch alignment {
            case .left: f.x = box.minX
            case .centerX: f.x = box.midX - f.width / 2
            case .right: f.x = box.maxX - f.width
            case .top: f.y = box.minY
            case .centerY: f.y = box.midY - f.height / 2
            case .bottom: f.y = box.maxY - f.height
            }
            item.frame = item.frame.offsetBy(Point(x: f.x - old.x, y: f.y - old.y))
        }
    }

    /// Spaces three or more items with equal gaps between the outermost two.
    func distribute(_ axis: Axis) {
        let horizontal = axis == .horizontal
        let items = selectedItems.sorted {
            horizontal ? $0.bounds.minX < $1.bounds.minX : $0.bounds.minY < $1.bounds.minY
        }
        guard items.count > 2, let box = selectionFrame else { return }
        let used = items.reduce(0) { $0 + (horizontal ? $1.bounds.width : $1.bounds.height) }
        let gap = ((horizontal ? box.width : box.height) - used) / Double(items.count - 1)
        var cursor = horizontal ? box.minX : box.minY
        var origins: [UUID: Double] = [:]
        for item in items {
            origins[item.id] = cursor
            cursor += (horizontal ? item.bounds.width : item.bounds.height) + gap
        }
        updateSelected { item in
            guard let origin = origins[item.id] else { return }
            let own = item.bounds
            let delta = horizontal ? Point(x: origin - own.x, y: 0) : Point(x: 0, y: origin - own.y)
            item.frame = item.frame.offsetBy(delta)
        }
    }

    func bringToFront() {
        let moving = selectionWithContents
        change { board in
            board.items =
                board.items.filter { !moving.contains($0.id) }
                + board.items.filter { moving.contains($0.id) }
        }
    }

    func sendToBack() {
        let moving = selectionWithContents
        change { board in
            board.items =
                board.items.filter { moving.contains($0.id) }
                + board.items.filter { !moving.contains($0.id) }
        }
    }

    func setLocked(_ locked: Bool) {
        let chosen = selection.union(writing(on: selection))
        change { board in
            for i in board.items.indices where chosen.contains(board.items[i].id) {
                board.items[i].locked = locked
            }
        }
    }

    func group() {
        guard selection.count > 1 else { return }
        let id = UUID()
        // Writing goes with its note into the group, or leaves it for the group.
        let chosen = selection
        updateSelected { item in
            guard let note = note(of: item) else { return item.group = id }
            if chosen.contains(note.id) { return }
            item.leaveHolder()
            (item.meta.container, item.group) = (note.meta.container, id)
        }
    }

    func ungroup() { updateSelected { $0.group = nil } }

    func delete() {
        let going = selectionWithContents
        change { board in
            let doomed = Set(board.items.filter { going.contains($0.id) && board.isEditable($0) }.map(\.id))
            board.items.removeAll { doomed.contains($0.id) }
        }
        forgetMissing()
    }

    /// Turns the selection about its centre. Ink keeps its stored points; only transforms change.
    func rotate(by angle: Double, around pivot: Point? = nil) {
        guard angle != 0, let axis = pivot ?? selectionFrame?.center else { return }
        let selected = selection
        updateSelected { item in
            switch item.content {
            case .ink(var strokes):
                for i in strokes.indices { strokes[i].rotate(by: angle, around: axis) }
                item.content = .ink(strokes)
            case .connector(var line):
                if let id = line.start.item, !selected.contains(id) { line.start.item = nil }
                if let id = line.end.item, !selected.contains(id) { line.end.item = nil }
                line.start.point = line.start.point.rotated(by: angle, around: axis)
                line.end.point = line.end.point.rotated(by: angle, around: axis)
                item.content = .connector(line)
            default:
                let centre = item.frame.center
                item.frame = item.frame.offsetBy(centre.rotated(by: angle, around: axis) - centre)
                item.rotation = (item.rotation + angle).remainder(dividingBy: 2 * .pi)
            }
        }
    }

    func resetRotation() { updateSelected { $0.rotation = 0 } }
}
