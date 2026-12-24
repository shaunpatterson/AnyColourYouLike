import Foundation

/// Which way a row goes in the reading order.
public enum ReadingStep: Int, CaseIterable, Sendable { case earlier = -1, later = 1 }

public extension Editor {
    /// The board as a list, worked out again only after a change.
    var outline: BoardOutline {
        access(keyPath: \.board)
        if let storedOutline, storedOutline.revision == revision { return storedOutline.outline }
        let made = BoardOutline(board, bounds: storedIndex.bounds)
        storedOutline = (revision, made)
        return made
    }

    /// What moves when the row does. `nil` when there is nothing to move, as for a line that goes where it leads.
    internal func unit(ofRow id: UUID) -> TidyUnit? {
        let ids = outline.members(of: id)
        let items = index.positions(of: ids, in: board.items).map { board.items[$0] }
        return items.isEmpty ? nil : unit(items)
    }

    // MARK: Order

    /// Two rows next to each other in the reading order.
    private struct Neighbours {
        let parent: UUID?
        let order: [UUID]
        /// Where the earlier one is in `order`.
        let first: Int

        var swapped: [UUID] {
            var next = order
            next.swapAt(first, first + 1)
            return next
        }
    }

    private func neighbours(of id: UUID, _ step: ReadingStep) -> Neighbours? {
        guard let row = outline.row(id), row.kind != .line else { return nil }
        let order = outline.siblings(in: row.parent)
        guard let i = order.firstIndex(of: id), order.indices.contains(i + step.rawValue) else { return nil }
        return Neighbours(parent: row.parent, order: order, first: min(i, i + step.rawValue))
    }

    /// Whether the row has a neighbour to trade places with, and both may be moved.
    func canMove(_ id: UUID, _ step: ReadingStep) -> Bool {
        guard !isReadOnly, let pair = neighbours(of: id, step) else { return false }
        return pair.order[pair.first...(pair.first + 1)].allSatisfy { unit(ofRow: $0)?.isMovable == true }
    }

    /// Reads a row one place earlier or later among those in the same frame or group.
    ///
    /// The order is that of the places on the board, so it trades places with its neighbour. Where that would not
    /// change the order, or put one thing on another, what comes after makes room.
    /// Returns `false` when it can go no further.
    @discardableResult
    func move(_ id: UUID, _ step: ReadingStep) -> Bool {
        guard canMove(id, step), let pair = neighbours(of: id, step) else { return false }
        let units = pair.order.compactMap(unit(ofRow:))
        guard units.count == pair.order.count else { return false }
        let frame = pair.parent.flatMap(item).flatMap { $0.isContainer ? $0 : nil }
        let trade = PlaceTrade(boxes: units.map(\.box), first: pair.first, frame: frame?.frame)
        var fallback: ((inout Board) -> Void)?
        for corners in trade.ways {
            let places = zip(units, corners).filter { $1 != Point(x: $0.box.x, y: $0.box.y) }
            guard places.allSatisfy(\.0.isMovable) else { continue }
            let body = Self.placing(places.map { (unit: $0, corner: $1) }, in: frame)
            guard BoardOutline(outcome(of: body)).siblings(in: pair.parent) == pair.swapped else { continue }
            if !trade.crowds(corners) {
                change(body)
                return true
            }
            if fallback == nil { fallback = body }
        }
        if let fallback { change(fallback) }
        return fallback != nil
    }
}

/// Where boxes can go for one of them to trade places with the next in the reading order.
struct PlaceTrade {
    private static let gap = TidyLayout.gap

    /// In reading order.
    let boxes: [Rect]
    /// It and the one after it trade places.
    let first: Int
    /// The frame they are all in, if they are in one.
    let frame: Rect?

    private var a: Rect { boxes[first] }
    private var b: Rect { boxes[first + 1] }

    private func corners(first one: Point, second two: Point) -> [Point] {
        var places = boxes.map { Point(x: $0.x, y: $0.y) }
        (places[first], places[first + 1]) = (one, two)
        return places
    }

    /// The corners of all boxes, what disturbs least first. Not all of them change the order: that has to be tried.
    var ways: [[Point]] {
        var found = [
            // Beside each other, together as wide as they were.
            corners(first: Point(x: b.maxX - a.width, y: a.y), second: Point(x: a.x, y: b.y)),
            corners(first: Point(x: b.x, y: b.y), second: Point(x: a.x, y: a.y)),
            inRowOfTheirOwn,
            corners(first: Point(x: b.x, y: a.y), second: Point(x: a.x, y: b.y)),
        ]
        if let frame {
            var order = Array(boxes.indices)
            order.swapAt(first, first + 1)
            let corner = Point(x: frame.x + Self.gap, y: frame.y + Self.gap)
            found.append(TidyLayout.grid(boxes, in: order, from: corner, around: []))
        }
        return found
    }

    /// The two side by side below what comes before them, and what comes after moved down to make room.
    private var inRowOfTheirOwn: [Point] {
        let top = boxes[..<first].map(\.maxY).max().map { $0 + Self.gap } ?? min(a.y, b.y)
        let left = min(a.x, b.x)
        var places = corners(
            first: Point(x: left + b.width + Self.gap, y: top), second: Point(x: left, y: top))
        let next = top + max(a.height, b.height) + Self.gap
        let shift = max(0, next - (boxes[(first + 2)...].map(\.minY).min() ?? next))
        for i in boxes.indices.dropFirst(first + 2) { places[i].y += shift }
        return places
    }

    /// Whether either of the two would lie on something it did not lie on before.
    func crowds(_ corners: [Point]) -> Bool {
        let after = zip(boxes, corners).map { Rect(x: $1.x, y: $1.y, width: $0.width, height: $0.height) }
        func isCovering(_ i: Int, _ j: Int, _ all: [Rect]) -> Bool { all[i].insetBy(1).intersects(all[j].insetBy(1)) }
        return [first, first + 1].contains { i in
            boxes.indices.contains { j in j != i && isCovering(i, j, after) && !isCovering(i, j, boxes) }
        }
    }
}
