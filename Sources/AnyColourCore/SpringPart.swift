import Foundation

/// The layout of things that are all joined, one way or another.
struct SpringPart {
    private static let starts = 14
    /// Pairs of nodes that are looked at in all, which bounds the time.
    private static let effort = 2_600_000

    private let nodes: [SpringLayout.Node]
    private let edges: [SpringLayout.Edge]
    /// How far apart each two should be, row after row.
    private let wanted: [Double]
    private let hasFixed: Bool

    init(_ nodes: [SpringLayout.Node], _ edges: [SpringLayout.Edge]) {
        (self.nodes, self.edges) = (nodes, edges)
        hasFixed = nodes.contains(where: \.isFixed)
        wanted = Self.distances(nodes, edges)
    }

    func solved() -> [Point] {
        let count = nodes.count
        guard count > 1, nodes.contains(where: { !$0.isFixed }) else { return nodes.map(\.box.center) }
        let isKept = nodes.allSatisfy(\.isPlaced)
        let rounds = max(12, min(90, Self.effort / (count * count)))
        let tries = max(1, min(Self.starts, Self.effort / (count * count * rounds)))
        var best: (score: Double, places: [Point])?
        for seed in 0..<tries {
            let isAsItWas = seed == 0 && isKept
            var places = isAsItWas ? nodes.map(\.box.center) : start(seed)
            if isAsItWas { places = apart(places) }
            relax(&places, rounds: rounds)
            if !hasFixed, !isAsItWas { places = levelled(places) }
            for _ in 0..<10 {
                stretchLines(&places)
                clearLines(&places)
                pushApart(&places)
            }
            // What somebody arranged is only given up for something clearly better.
            let cost = score(places) - (isAsItWas ? 1.5 : 0)
            if best.map({ cost < $0.score - 1e-9 }) ?? true { best = (cost, places) }
        }
        return best?.places ?? nodes.map(\.box.center)
    }

    // MARK: Distances

    private static func radius(_ node: SpringLayout.Node) -> Double { max(node.box.width, node.box.height) / 2 }

    /// The shortest way along the lines between each two.
    private static func distances(_ nodes: [SpringLayout.Node], _ edges: [SpringLayout.Edge]) -> [Double] {
        let count = nodes.count
        var next = [[(node: Int, length: Double)]](repeating: [], count: count)
        for edge in edges {
            let length = radius(nodes[edge.from]) + radius(nodes[edge.to]) + SpringLayout.room(for: edge)
            next[edge.from].append((edge.to, length))
            next[edge.to].append((edge.from, length))
        }
        var all = [Double](repeating: .infinity, count: count * count)
        for start in 0..<count {
            all[start * count + start] = 0
            var (queue, at) = ([start], 0)
            var isWaiting = [Bool](repeating: false, count: count)
            while at < queue.count {
                let node = queue[at]
                at += 1
                isWaiting[node] = false
                for (other, length) in next[node]
                where all[start * count + node] + length < all[start * count + other] - 1e-9 {
                    all[start * count + other] = all[start * count + node] + length
                    if !isWaiting[other] { queue.append(other) }
                    isWaiting[other] = true
                }
            }
        }
        return all
    }

    // MARK: Moving

    /// Somewhere to begin, which is another place for each seed.
    private func start(_ seed: Int) -> [Point] {
        var state = UInt64(seed + 1) &* 0x9E37_79B9_7F4A_7C15
        func chance() -> Double {
            state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
            return Double(state >> 33) / Double(1 << 31)
        }
        let reach = 60 * Double(nodes.count).squareRoot()
        let held = nodes.filter(\.isFixed).map(\.box.center)
        let middle = held.reduce(Point.zero) {
            Point(x: $0.x + $1.x / Double(held.count), y: $0.y + $1.y / Double(held.count))
        }
        return nodes.map { node in
            let (angle, distance) = (chance() * 2 * .pi, chance().squareRoot() * reach)
            guard !node.isFixed else { return node.box.center }
            return Point(x: middle.x + distance * cos(angle), y: middle.y + distance * sin(angle))
        }
    }

    /// Nothing can be pushed away from what is in the same place.
    private func apart(_ places: [Point]) -> [Point] {
        places.enumerated().map { i, p in
            nodes[i].isFixed ? p : Point(x: p.x + 0.01 * cos(Double(i) * 2.4), y: p.y + 0.01 * sin(Double(i) * 2.4))
        }
    }

    /// Each node in turn goes where the others would have it on the whole.
    private func relax(_ places: inout [Point], rounds: Int) {
        let count = nodes.count
        for _ in 0..<rounds {
            var furthest = 0.0
            for i in 0..<count where !nodes[i].isFixed {
                let here = places[i]
                var (x, y, total) = (0.0, 0.0, 0.0)
                for j in 0..<count where j != i {
                    let length = wanted[i * count + j]
                    guard length.isFinite else { continue }
                    let weight = 1 / (length * length)
                    let (dx, dy) = (here.x - places[j].x, here.y - places[j].y)
                    let now = max((dx * dx + dy * dy).squareRoot(), 1e-6)
                    x += weight * (places[j].x + dx * length / now)
                    y += weight * (places[j].y + dy * length / now)
                    total += weight
                }
                guard total > 0 else { continue }
                let next = Point(x: x / total, y: y / total)
                furthest = max(furthest, next.distance(to: here))
                places[i] = next
            }
            if furthest < 0.2 { break }
        }
    }

    /// Turned so that it is wider than high, with most arrows from left to right.
    private func levelled(_ places: [Point]) -> [Point] {
        let count = Double(places.count)
        let middle = places.reduce(Point.zero) { Point(x: $0.x + $1.x / count, y: $0.y + $1.y / count) }
        var (xx, xy, yy) = (0.0, 0.0, 0.0)
        for p in places {
            let d = p - middle
            (xx, xy, yy) = (xx + d.x * d.x, xy + d.x * d.y, yy + d.y * d.y)
        }
        var turned = places.map { $0.rotated(by: -atan2(2 * xy, xx - yy) / 2, around: middle) }
        let along = edges.reduce(0) { $0 + turned[$1.to].x - turned[$1.from].x }
        if along < 0 { turned = turned.map { Point(x: 2 * middle.x - $0.x, y: $0.y) } }
        return turned
    }

    /// Makes room for the words of lines, with some of the line to see on both sides.
    private func stretchLines(_ places: inout [Point]) {
        for edge in edges {
            let (a, b) = (places[edge.from], places[edge.to])
            let least = Self.radius(nodes[edge.from]) + Self.radius(nodes[edge.to]) + max(56, edge.label + 44)
            let length = max(a.distance(to: b), 1e-6)
            guard length < least else { continue }
            let push = Self.scaled(b - a, (least - length) / length)
            let share = nodes[edge.from].isFixed ? 1 : nodes[edge.to].isFixed ? 0 : 0.5
            if !nodes[edge.to].isFixed { places[edge.to] = b + Self.scaled(push, share) }
            if !nodes[edge.from].isFixed { places[edge.from] = a - Self.scaled(push, 1 - share) }
        }
    }

    /// Moves nodes off lines that only pass by.
    private func clearLines(_ places: inout [Point]) {
        for edge in edges {
            for i in nodes.indices where i != edge.from && i != edge.to {
                let (a, b, p) = (places[edge.from], places[edge.to], places[i])
                let reach = Self.radius(nodes[i]) + 16
                let near = Self.nearest(to: p, from: a, to: b)
                let distance = near.point.distance(to: p)
                guard distance < reach, near.share > 0.02, near.share < 0.98 else { continue }
                let along = b - a
                let length = max(a.distance(to: b), 1e-6)
                let side = (p.x - a.x) * along.y - (p.y - a.y) * along.x >= 0 ? 1.0 : -1
                let push = Point(
                    x: side * along.y / length * (reach - distance), y: -side * along.x / length * (reach - distance))
                if !nodes[i].isFixed { places[i] = p + Self.scaled(push, 0.7) }
                if !nodes[edge.from].isFixed { places[edge.from] = a - Self.scaled(push, 0.3) }
                if !nodes[edge.to].isFixed { places[edge.to] = b - Self.scaled(push, 0.3) }
            }
        }
    }

    private static func scaled(_ p: Point, _ factor: Double) -> Point { Point(x: p.x * factor, y: p.y * factor) }

    private static func nearest(to p: Point, from a: Point, to b: Point) -> (point: Point, share: Double) {
        let d = b - a
        let length = d.x * d.x + d.y * d.y
        let share = length == 0 ? 0 : max(0, min(1, ((p.x - a.x) * d.x + (p.y - a.y) * d.y) / length))
        return (Point(x: a.x + share * d.x, y: a.y + share * d.y), share)
    }

    private func pushApart(_ places: inout [Point]) {
        for _ in 0..<12 {
            var isDone = true
            for i in nodes.indices {
                for j in nodes.indices.dropFirst(i + 1) where !(nodes[i].isFixed && nodes[j].isFixed) {
                    let (a, b) = (nodes[i].box, nodes[j].box)
                    let d = places[j] - places[i]
                    let x = (a.width + b.width) / 2 + SpringLayout.gap - abs(d.x)
                    let y = (a.height + b.height) / 2 + SpringLayout.gap - abs(d.y)
                    guard x > 0, y > 0 else { continue }
                    isDone = false
                    let push = x < y ? Point(x: d.x < 0 ? -x : x, y: 0) : Point(x: 0, y: d.y < 0 ? -y : y)
                    let share = nodes[i].isFixed ? 1 : nodes[j].isFixed ? 0 : 0.5
                    places[j] += Self.scaled(push, share)
                    places[i] -= Self.scaled(push, 1 - share)
                }
            }
            if isDone { return }
        }
    }

    // MARK: How good it is

    /// Lower is better: lines that cross, lines through nodes, and distances that are not as wanted.
    private func score(_ places: [Point]) -> Double {
        var total = 0.0
        for (n, edge) in edges.enumerated() {
            let (a, b) = (places[edge.from], places[edge.to])
            for other in edges[(n + 1)...]
            where other.from != edge.from && other.from != edge.to && other.to != edge.from && other.to != edge.to {
                if Self.cross(a, b, places[other.from], places[other.to]) { total += 1 }
            }
            for i in nodes.indices where i != edge.from && i != edge.to {
                let near = Self.nearest(to: places[i], from: a, to: b).point
                if near.distance(to: places[i]) < Self.radius(nodes[i]) + 6 { total += 2 }
            }
        }
        var (strain, pairs) = (0.0, 0.0)
        for i in nodes.indices {
            for j in nodes.indices.dropFirst(i + 1) {
                let length = wanted[i * nodes.count + j]
                let share = (places[i].distance(to: places[j]) - length) / length
                strain += share * share
                pairs += 1
            }
        }
        return total + 12 * strain / max(pairs, 1)
    }

    private static func cross(_ a: Point, _ b: Point, _ c: Point, _ d: Point) -> Bool {
        func side(_ p: Point, _ q: Point, _ r: Point) -> Double {
            (q.x - p.x) * (r.y - p.y) - (q.y - p.y) * (r.x - p.x)
        }
        return side(a, b, c) * side(a, b, d) < 0 && side(c, d, a) * side(c, d, b) < 0
    }
}
