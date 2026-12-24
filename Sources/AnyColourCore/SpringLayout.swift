import Foundation

/// Sets out things joined by lines so that those that are joined are near each other and the rest are not: as if every
/// two were held apart by a spring as long as the way between them. The same input always gives the same result.
struct SpringLayout {
    struct Node {
        /// Only its size counts, unless it is `isPlaced`.
        var box: Rect
        /// Stays where it is.
        var isFixed = false
        /// Where it is now says something, and is tried first.
        var isPlaced = false
    }

    struct Edge {
        var from: Int
        var to: Int
        /// How much room the words on it take.
        var label = 0.0
    }

    /// Between boxes, always.
    static let gap = 24.0
    private static let lineRoom = 110.0
    private static let labelMargin = 56.0
    /// Between parts that are not joined.
    private static let partGap = 72.0

    /// The middle of each node.
    private(set) var places: [Point]

    init(_ nodes: [Node], _ edges: [Edge]) {
        places = nodes.map(\.box.center)
        let sound = edges.filter { $0.from != $0.to }
        let parts = Self.parts(count: nodes.count, sound)
        var loose: [[Int]] = []
        for part in parts {
            let spot = Dictionary(uniqueKeysWithValues: part.enumerated().map { ($1, $0) })
            let inner = sound.compactMap { edge -> Edge? in
                guard let from = spot[edge.from], let to = spot[edge.to] else { return nil }
                return Edge(from: from, to: to, label: edge.label)
            }
            let solved = SpringPart(part.map { nodes[$0] }, inner).solved()
            for (i, place) in zip(part, solved) { places[i] = place }
            if !part.contains(where: { nodes[$0].isFixed }) { loose.append(part) }
        }
        pack(loose, nodes)
        settle(nodes)
    }

    /// The length a line should have between the edges of what it joins.
    static func room(for edge: Edge) -> Double { max(lineRoom, edge.label + labelMargin) }

    private static func parts(count: Int, _ edges: [Edge]) -> [[Int]] {
        var root = Array(0..<count)
        func find(_ i: Int) -> Int {
            var i = i
            while root[i] != i {
                root[i] = root[root[i]]
                i = root[i]
            }
            return i
        }
        for edge in edges {
            let (a, b) = (find(edge.from), find(edge.to))
            root[max(a, b)] = min(a, b)
        }
        var parts: [Int: [Int]] = [:]
        for i in 0..<count { parts[find(i), default: []].append(i) }
        return parts.sorted { $0.key < $1.key }.map(\.value)
    }

    // MARK: Parts beside each other

    private func area(_ part: [Int], _ nodes: [Node]) -> Rect {
        let boxes = part.map { nodes[$0].box.centred(at: places[$0]) }
        return boxes.dropFirst().reduce(boxes[0]) { $0.union($1) }
    }

    /// Puts parts in rows, the largest first, next to those that have to stay.
    private mutating func pack(_ parts: [[Int]], _ nodes: [Node]) {
        let fixed = Set(nodes.indices).subtracting(parts.joined())
        guard parts.count > 1 || !fixed.isEmpty, !parts.isEmpty else { return }
        let areas = parts.map { area($0, nodes) }
        let order = parts.indices.sorted {
            (-areas[$0].width * areas[$0].height, $0) < (-areas[$1].width * areas[$1].height, $1)
        }
        let total = areas.reduce(0) { $0 + ($1.width + Self.partGap) * ($1.height + Self.partGap) }
        let width = max((total * 1.7).squareRoot(), areas.map(\.width).max() ?? 0)
        var start = Point(x: areas[order[0]].x, y: areas[order[0]].y)
        if !fixed.isEmpty {
            let held = area(fixed.sorted(), nodes)
            start = Point(x: held.maxX + Self.partGap, y: held.minY)
        }
        var (corner, height) = (start, 0.0)
        for i in order {
            if corner.x > start.x, corner.x + areas[i].width > start.x + width {
                corner = Point(x: start.x, y: corner.y + height + Self.partGap)
                height = 0
            }
            let shift = corner - Point(x: areas[i].x, y: areas[i].y)
            for node in parts[i] { places[node] += shift }
            corner.x += areas[i].width + Self.partGap
            height = max(height, areas[i].height)
        }
    }

    // MARK: Nothing on top of anything

    /// Moves whatever still lies on something to the nearest place where it does not.
    private mutating func settle(_ nodes: [Node]) {
        var held: [Rect] = []
        let order = nodes.indices.filter { nodes[$0].isFixed } + nodes.indices.filter { !nodes[$0].isFixed }
        for i in order {
            let box = nodes[i].box.centred(at: places[i])
            guard !nodes[i].isFixed else {
                held.append(box)
                continue
            }
            var (spot, turn) = (box, 0)
            // A hair less than the gap, which others have just been pushed apart by.
            while held.contains(where: { $0.isWithin(Self.gap - 1, of: spot) }) {
                turn += 1
                let (angle, reach) = (Double(turn) * 2.4, 14 * Double(turn).squareRoot())
                spot = box.offsetBy(Point(x: reach * cos(angle), y: reach * sin(angle)))
            }
            places[i] = spot.center
            held.append(spot)
        }
    }
}

extension Rect {
    func centred(at p: Point) -> Self { Self(x: p.x - width / 2, y: p.y - height / 2, width: width, height: height) }

    func isWithin(_ gap: Double, of other: Self) -> Bool {
        minX - gap < other.maxX && other.minX < maxX + gap && minY - gap < other.maxY && other.minY < maxY + gap
    }
}
