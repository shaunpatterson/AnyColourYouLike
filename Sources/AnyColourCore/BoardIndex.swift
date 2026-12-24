import Foundation

/// Where every item of a board is, so that the few in one place are found without working out the shape of the rest.
///
/// `Editor` keeps it in step by comparing the board before and after each change, once everything that follows from
/// the change has been done. The areas lie side by side in memory, so checking them all takes microseconds
/// for tens of thousands of items: there is no tree to keep balanced.
package struct BoardIndex {
    /// `Item.bounds` of every item, in board order.
    package private(set) var bounds: [Rect] = []
    /// `Item.extent` of every item, in board order. It holds everything drawn, and so everything that can be hit.
    package private(set) var extents: [Rect] = []
    /// Where the frames are, back to front, which is asked for on every step of a drag.
    private(set) var containers: [Int] = []
    private var positions: [UUID: Int] = [:]
    /// A damaged file may use one identifier twice.
    private var isUnique: Bool { positions.count == extents.count }

    package init(_ items: [Item]) { rebuild(items) }

    private mutating func rebuild(_ items: [Item]) {
        bounds = items.map(\.bounds)
        extents = items.map(\.extent)
        place(items)
    }

    private mutating func place(_ items: [Item]) {
        positions = Dictionary(items.enumerated().map { ($1.id, $0) }) { first, _ in first }
        containers = items.indices.filter { items[$0].isContainer }
    }

    // MARK: Looking up

    package func position(of id: UUID) -> Int? { positions[id] }

    /// Where the items with these identifiers are, back to front.
    func positions(of ids: Set<UUID>, in items: [Item]) -> [Int] {
        if ids.isEmpty { return [] }
        guard isUnique else { return items.indices.filter { ids.contains(items[$0].id) } }
        return ids.compactMap { positions[$0] }.sorted()
    }

    /// Items that may have something in `area`, back to front.
    package func positions(near area: Rect) -> [Int] {
        extents.indices.filter { extents[$0].intersects(area) }
    }

    // MARK: Keeping up

    /// Follows a change to one item that keeps its identifier.
    package mutating func replace(at i: Int, with item: Item) {
        (bounds[i], extents[i]) = (item.bounds, item.extent)
        let listed = containers.firstIndex(of: i)
        if item.isContainer, listed == nil {
            containers = (containers + [i]).sorted()
        } else if !item.isContainer, let listed {
            containers.remove(at: listed)
        }
    }

    /// Follows a change, returning the areas to draw again, or `nil` when that is everything.
    mutating func update(from old: [Item], to new: [Item]) -> [Rect]? {
        guard old.count == new.count, old.indices.allSatisfy({ old[$0].id == new[$0].id }) else {
            return restructure(from: old, to: new)
        }
        var areas: [Rect] = []
        for i in old.indices where old[i] != new[i] {
            areas.append(extents[i])
            replace(at: i, with: new[i])
            areas.append(extents[i])
        }
        return areas
    }

    /// Items were added, removed or put in another order.
    private mutating func restructure(from old: [Item], to new: [Item]) -> [Rect]? {
        let shorter = min(old.count, new.count)
        let start = (0..<shorter).first { old[$0] != new[$0] } ?? shorter
        let end =
            (0..<(shorter - start)).first { old[old.count - 1 - $0] != new[new.count - 1 - $0] }
            ?? shorter - start
        let before = start..<(old.count - end)
        let after = start..<(new.count - end)
        guard isUnique else {
            rebuild(new)
            return nil
        }
        var areas: [Rect] = []
        var kept: [Int] = []
        var nextBounds: [Rect] = []
        var nextExtents: [Rect] = []
        for item in new[after] {
            if let i = positions[item.id], before.contains(i) {
                kept.append(i)
                if old[i] == item {
                    nextBounds.append(bounds[i])
                    nextExtents.append(extents[i])
                    continue
                }
                areas.append(extents[i])
            }
            nextBounds.append(item.bounds)
            nextExtents.append(item.extent)
            areas.append(item.extent)
        }
        // What changed places with something else may now be over it or under it.
        let still = kept.isSorted ? Set(kept) : CollaborationOrder.increasing(kept, by: <)
        areas += before.filter { !still.contains($0) }.map { extents[$0] }
        bounds.replaceSubrange(before, with: nextBounds)
        extents.replaceSubrange(before, with: nextExtents)
        if before.isEmpty, end == 0 {
            for i in after where positions[new[i].id] == nil { positions[new[i].id] = i }
            containers += after.filter { new[$0].isContainer }
        } else {
            place(new)
        }
        return areas
    }
}

private extension [Int] {
    var isSorted: Bool { zip(self, dropFirst()).allSatisfy { $0 < $1 } }
}
