import Foundation

/// What Make Room keeps whole: groups, frames and tables with what is in them, notes with what is written on them,
/// knowledge maps, and what lies on a picture.
struct RoomUnits {
    struct Unit {
        /// Where its members are on the board.
        var places: [Int] = []
        /// Around all of it that can be seen, but for lines, unless it has nothing else.
        var box: Rect?
        var isOnlyLines = true
        /// Whether it has to stay, because some of it does.
        var isLocked = false
        var isVisible = false
    }

    private(set) var all: [Unit] = []
    /// Of each item, whether it can be seen and is where things may move.
    private(set) var counts: [Bool]
    /// Lines by themselves with one end attached.
    private var halfAttached: [(id: UUID, line: Connector)] = []

    /// `index` is that of `board`.
    init(_ board: Board, _ index: BoardIndex, _ line: RoomLine) {
        let items = board.items
        let scope = line.page.map { board.contents(of: [$0]) }
        let layers = board.layers.isEmpty ? [:] : Dictionary(board.layers.map { ($0.id, $0) }) { first, _ in first }
        func layer(of item: Item) -> Layer? { layers.isEmpty ? nil : item.meta.layer.flatMap { layers[$0] } }
        let isLocked = items.map { $0.locked || layer(of: $0)?.locked == true }
        let isShown = items.map { layer(of: $0)?.hidden != true }
        let isInScope = items.map { scope?.contains($0.id) ?? true }

        var joined = Joined(items.count)
        joined.whatBelongsTogether(items, index, apartFrom: line.page)
        joined.whatLiesOnThings(items, index.bounds, line, isLocked)

        counts = zip(isShown, isInScope).map { $0 && $1 }
        var units = [Unit](repeating: Unit(), count: items.count)
        for i in items.indices {
            let root = joined.root(of: i)
            units[root].places.append(i)
            // What is partly on the page would be torn apart.
            if isLocked[i] || !isInScope[i] { units[root].isLocked = true }
            guard counts[i] else { continue }
            units[root].isVisible = true
            units[root].add(index.bounds[i], isLine: items[i].isConnector)
        }
        for unit in units where !unit.places.isEmpty {
            if unit.places.count == 1, case .connector(let connector) = items[unit.places[0]].content,
                connector.start.item != nil || connector.end.item != nil
            {
                let isWhole = connector.start.item != nil && connector.end.item != nil
                if !isWhole, !unit.isLocked, unit.isVisible {
                    halfAttached.append((items[unit.places[0]].id, connector))
                }
            } else {
                all.append(unit)
            }
        }
    }

    /// Of lines by themselves with one end attached, those whose other end is beyond the line, and whether it is the
    /// start.
    func looseEnds(beyond position: Double, _ way: RoomLine.Way) -> [UUID: Bool] {
        let found = halfAttached.compactMap { id, line -> (UUID, Bool)? in
            let isStart = line.start.item == nil
            return way.along(isStart ? line.start.point : line.end.point) > position ? (id, isStart) : nil
        }
        return Dictionary(found) { first, _ in first }
    }
}

private extension RoomUnits.Unit {
    mutating func add(_ area: Rect, isLine: Bool) {
        if isLine, !isOnlyLines { return }
        // The first thing that is no line takes the place of any lines before it.
        if !isLine, isOnlyLines { (box, isOnlyLines) = (nil, false) }
        box = box?.union(area) ?? area
    }
}

/// Which items go together, by their places on the board.
private struct Joined {
    private var parents: [Int]

    init(_ count: Int) { parents = Array(0..<count) }

    mutating func root(of i: Int) -> Int {
        var i = i
        while parents[i] != i {
            parents[i] = parents[parents[i]]
            i = parents[i]
        }
        return i
    }

    private mutating func join(_ a: Int, _ b: Int) {
        let roots = (root(of: a), root(of: b))
        // The one at the back stands for them all.
        parents[max(roots.0, roots.1)] = min(roots.0, roots.1)
    }

    /// `page` is the one that the line is on, whose contents need not stay together.
    mutating func whatBelongsTogether(_ items: [Item], _ index: BoardIndex, apartFrom page: UUID?) {
        var groups: [UUID: Int] = [:]
        for (i, item) in items.enumerated() {
            if let group = item.group {
                if let other = groups[group] { join(i, other) } else { groups[group] = i }
            }
            if let holder = item.holder, holder != page, let place = index.position(of: holder) { join(i, place) }
            guard let ends = item.ends, let from = index.position(of: ends.from), let to = index.position(of: ends.to)
            else { continue }
            if item.isMapPart || items[from].isMapPart && items[to].isMapPart {
                join(i, from)
                join(from, to)
            }
        }
    }

    /// Keeps what is drawn on a picture or a note on it, and answers under their covers.
    mutating func whatLiesOnThings(_ items: [Item], _ bounds: [Rect], _ line: RoomLine, _ isLocked: [Bool]) {
        let (way, position) = (line.way, line.position)
        for (i, item) in items.enumerated() {
            let (box, isCover) = (bounds[i], item.isCover)
            // On something locked, which is a background, things are free to move. What it covers is not.
            guard isCover || !isLocked[i] && item.isWrittenOn else { continue }
            // What lies on something that is on one side of the line is on the same side.
            let isCut = way.low(box) < position && position < way.high(box)
            guard isCut || isCover && isLocked[i] else { continue }
            for j in isCover ? 0..<i : (i + 1)..<items.count
            where box.contains(bounds[j].center) && !bounds[j].encloses(box) && !items[j].isConnector
                && !items[j].isContainer
            {
                join(i, j)
            }
        }
    }
}

private extension Item {
    var isMapPart: Bool { mapPart != nil }

    /// Whether people write on it without that being attached to it.
    var isWrittenOn: Bool {
        switch content {
        case .picture, .sticky: true
        default: false
        }
    }
}
