import Foundation

public extension Editor {
    // MARK: Arrange

    func move(by delta: Point) {
        updateSelected { item in
            if case .connector(var c) = item.content {
                // Dragging a connector detaches an end unless what it points at moves too.
                if let id = c.start.item, !selection.contains(id) { c.start.item = nil }
                if let id = c.end.item, !selection.contains(id) { c.end.item = nil }
                item.content = .connector(c)
            }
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

    func matchSize() {
        guard let reference = selectedItems.last?.frame else { return }
        updateSelected { item in
            item.frame = Rect(x: item.frame.x, y: item.frame.y, width: reference.width, height: reference.height)
        }
    }

    func align(_ alignment: Alignment) {
        guard let box = selectionFrame, selection.count > 1 else { return }
        updateSelected { item in
            var f = item.frame
            switch alignment {
            case .left: f.x = box.minX
            case .centerX: f.x = box.midX - f.width / 2
            case .right: f.x = box.maxX - f.width
            case .top: f.y = box.minY
            case .centerY: f.y = box.midY - f.height / 2
            case .bottom: f.y = box.maxY - f.height
            }
            item.frame = f
        }
    }

    /// Spaces three or more items with equal gaps between the outermost two.
    func distribute(_ axis: Axis) {
        let horizontal = axis == .horizontal
        let items = selectedItems.sorted {
            horizontal ? $0.frame.minX < $1.frame.minX : $0.frame.minY < $1.frame.minY
        }
        guard items.count > 2, let box = selectionFrame else { return }
        let used = items.reduce(0) { $0 + (horizontal ? $1.frame.width : $1.frame.height) }
        let gap = ((horizontal ? box.width : box.height) - used) / Double(items.count - 1)
        var cursor = horizontal ? box.minX : box.minY
        var origins: [UUID: Double] = [:]
        for item in items {
            origins[item.id] = cursor
            cursor += (horizontal ? item.frame.width : item.frame.height) + gap
        }
        updateSelected { item in
            guard let origin = origins[item.id] else { return }
            var f = item.frame
            if horizontal { f.x = origin } else { f.y = origin }
            item.frame = f
        }
    }

    func bringToFront() {
        change { board in
            board.items =
                board.items.filter { !selection.contains($0.id) }
                + board.items.filter { selection.contains($0.id) }
        }
    }

    func sendToBack() {
        change { board in
            board.items =
                board.items.filter { selection.contains($0.id) }
                + board.items.filter { !selection.contains($0.id) }
        }
    }

    func setLocked(_ locked: Bool) {
        change { board in
            for i in board.items.indices where selection.contains(board.items[i].id) {
                board.items[i].locked = locked
            }
        }
    }

    func group() {
        guard selection.count > 1 else { return }
        let id = UUID()
        updateSelected { $0.group = id }
    }

    func ungroup() { updateSelected { $0.group = nil } }

    func delete() {
        change { board in board.items.removeAll { selection.contains($0.id) && !$0.locked } }
        selection.formIntersection(board.items.map(\.id))
    }
}
