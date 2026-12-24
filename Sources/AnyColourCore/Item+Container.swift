import Foundation

public extension Item {
    /// Whether this is a frame, as people know it: a titled region that holds items.
    var isContainer: Bool {
        if case .shape(let shape) = content { shape.container == true } else { false }
    }

    internal var isConnector: Bool {
        if case .connector = content { true } else { false }
    }

    /// Whether other items can sit in it.
    internal var canHold: Bool {
        if case .table = content { true } else { isContainer }
    }

    /// The frame or table it moves along with.
    internal var holder: UUID? { meta.cell?.table ?? meta.container }

    /// Whether any of it is in `box`. Attached lines always count: where they are is worked out later.
    internal func reaches(_ box: Rect) -> Bool {
        switch content {
        case .ink(let strokes): strokes.contains { $0.bounds.intersects(box) }
        case .connector(let line): line.start.item != nil || line.end.item != nil || bounds.intersects(box)
        default: bounds.intersects(box)
        }
    }
}

public extension Board {
    /// Everything in the given frames and tables, and in the ones inside those.
    func contents(of holders: Set<UUID>) -> Set<UUID> {
        guard !holders.isEmpty, items.contains(where: { $0.holder != nil }) else { return [] }
        let held = Dictionary(grouping: items.filter { $0.holder != nil }, by: \.holder)
        var found: Set<UUID> = []
        var queue = Array(holders)
        while let id = queue.popLast() {
            for item in held[id] ?? [] where !holders.contains(item.id) && found.insert(item.id).inserted {
                queue.append(item.id)
            }
        }
        return found
    }

    /// The given frames with everything in them and nothing else, and the area they cover.
    func excerpt(of frames: [Item]) -> (board: Self, area: Rect)? {
        guard let first = frames.first else { return nil }
        let ids = Set(frames.map(\.id))
        let kept = ids.union(contents(of: ids))
        var board = self
        board.items = items.filter { kept.contains($0.id) }
        board.scenes = frames.map { BoardScene(id: $0.id, name: FrameTitle.text(of: $0), rect: $0.frame) }
        return (board, frames.dropFirst().reduce(first.frame) { $0.union($1.frame) })
    }
}

extension Rect {
    /// Clockwise from the top left.
    var corners: [Point] {
        [Handle.topLeft, .topRight, .bottomRight, .bottomLeft].map { $0.point(in: self) }
    }
}

public extension ItemMeta {
    /// Whether nothing here changes how the item is drawn or stacked, so that ink can be drawn in one go.
    var isPlain: Bool {
        var rest = self
        rest.container = nil
        return rest == Self()
    }

    /// What a mark just drawn in a frame carries: its layer and that frame, and nothing more.
    internal init(layer: UUID?, container: UUID?) {
        self.init(layer: layer)
        self.container = container
    }
}
