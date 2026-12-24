import Foundation

/// Carries the difference between two boards over to a third. Undo uses it while others are editing:
/// only what still is as this device left it gets undone.
struct CollaborationPatch {
    /// Change things even if the target has them differently.
    var force = false

    func apply(from old: Board, to new: Board, onto target: Board) -> Board {
        var result = target
        list(old.items, new.items, onto: &result.items, id: \.id, resolve: item)
        list(old.layers, new.layers, onto: &result.layers, id: \.id, resolve: whole)
        list(old.scenes, new.scenes, onto: &result.scenes, id: \.id, resolve: whole)
        field(\.title, old, new, &result)
        field(\.background, old, new, &result)
        field(\.showsGrid, old, new, &result)
        field(\.paper, old, new, &result)
        field(\.appearance, old, new, &result)
        field(\.scale, old, new, &result)
        return result
    }

    private func field<T: Equatable>(
        _ path: WritableKeyPath<Board, T>, _ old: Board, _ new: Board, _ result: inout Board
    ) {
        if old[keyPath: path] != new[keyPath: path], force || result[keyPath: path] == old[keyPath: path] {
            result[keyPath: path] = new[keyPath: path]
        }
    }

    /// What an element should become, given its old and new forms. `nil` removes it.
    private func whole<E: Equatable>(_ old: E?, _ new: E?, _ current: E) -> E? {
        force || current == old ? new : current
    }

    /// Like `whole`, but ink that both sides changed is merged stroke by stroke.
    private func item(_ old: Item?, _ new: Item?, _ current: Item) -> Item? {
        guard current != old, case .ink(var strokes) = current.content else { return whole(old, new, current) }
        let key = { (stroke: Stroke) in
            CollaborationStrokeKey(time: stroke.createdAt, seed: stroke.randomSeed, copy: 0)
        }
        list(Self.strokes(old), Self.strokes(new), onto: &strokes, id: key, resolve: whole)
        guard !strokes.isEmpty else { return nil }
        var next = current
        next.content = .ink(strokes)
        return next
    }

    private static func strokes(_ item: Item?) -> [Stroke] {
        if case .ink(let strokes) = item?.content { strokes } else { [] }
    }

    private func list<E: Equatable, ID: Hashable>(
        _ old: [E], _ new: [E], onto target: inout [E], id: (E) -> ID, resolve: (E?, E?, E) -> E?
    ) {
        guard old != new else { return }
        let before = Dictionary(old.map { (id($0), $0) }) { first, _ in first }
        let after = Dictionary(new.map { (id($0), $0) }) { first, _ in first }
        target = target.compactMap { current in
            let key = id(current)
            let (was, now) = (before[key], after[key])
            // Untouched by this change, or added by it (handled below).
            guard let was, was != now else { return current }
            return resolve(was, now, current)
        }
        let moved = Self.moved(old.map(id), new.map(id))
        for (i, element) in new.enumerated() {
            let key = id(element)
            let added = before[key] == nil
            guard added || moved.contains(key) else { continue }
            var placed = element
            if let at = target.firstIndex(where: { id($0) == key }) {
                if added {
                    if let merged = resolve(nil, element, target[at]) { target[at] = merged }
                    continue
                }
                placed = target.remove(at: at)
            } else if !added {
                continue
            }
            target.insert(placed, at: Self.index(in: target, after: new[..<i], id: id))
        }
    }

    /// Where something goes that was in front of `earlier`: just in front of the closest of those still here.
    private static func index<E, ID: Hashable>(in target: [E], after earlier: ArraySlice<E>, id: (E) -> ID) -> Int {
        for element in earlier.reversed() {
            let key = id(element)
            if let at = target.firstIndex(where: { id($0) == key }) { return at + 1 }
        }
        return 0
    }

    /// Elements whose order relative to the others changed.
    private static func moved<ID: Hashable>(_ old: [ID], _ new: [ID]) -> Set<ID> {
        let index = Dictionary(old.enumerated().map { ($1, $0) }) { first, _ in first }
        let common = new.compactMap { index[$0] }
        let still = CollaborationOrder.increasing(common, by: <)
        return Set(common.filter { !still.contains($0) }.map { old[$0] })
    }
}
