import Foundation

/// Bends the lines of a knowledge map: several between the same two so that they lie side by side, and one that would
/// run through something so that it goes round.
struct LineRouting {
    struct Line {
        let id: UUID
        let from: UUID
        let to: UUID
        let label: String
    }

    /// How far apart the outermost of two lines are, and of more.
    private static let spread = (two: 0.24, more: 0.4)
    private static let detours = [0, 0.1, -0.1, 0.17, -0.17, 0.25, -0.25, 0.34, -0.34, 0.45, -0.45]
    private static let labelHeight = 20.0
    private static let clearance = 8.0

    private let boxes: [UUID: Rect]
    /// In the order they came in, so that sums always come out the same.
    private let ids: [UUID]
    private let round: Set<UUID>
    /// Where labels have been put.
    private var labels: [Rect] = []

    /// `nodes` are all that lines should keep off.
    init(_ nodes: [Item]) {
        boxes = Dictionary(nodes.map { ($0.id, $0.bounds) }) { a, _ in a }
        ids = nodes.map(\.id)
        round = Set(nodes.filter(\.isRound).map(\.id))
    }

    /// `nil` for those that are straight.
    mutating func bends(of lines: [Line]) -> [UUID: LineBend?] {
        var groups: [[UUID]: [Line]] = [:]
        var order: [[UUID]] = []
        for line in lines {
            let pair = [min(line.from, line.to), max(line.from, line.to)]
            if groups[pair] == nil { order.append(pair) }
            groups[pair, default: []].append(line)
        }
        var bends: [UUID: LineBend?] = [:]
        for key in order {
            let group = groups[key] ?? []
            // Seen along the first line, as which identifier is the lower one is chance.
            let pair = [group[0].from, group[0].to]
            guard let a = boxes[pair[0]]?.center, let b = boxes[pair[1]]?.center else { continue }
            guard group.count > 1 else {
                let costs = Self.detours.map { ($0, cost(of: $0, group[0], from: a, to: b, besides: pair)) }
                let best = costs.min { $0.1 < $1.1 }?.0 ?? 0
                bends[group[0].id] = settled(best, group[0], pair, a, b)
                continue
            }
            for (place, line) in group.enumerated() {
                let reach = group.count == 2 ? Self.spread.two : Self.spread.more
                let share = (Double(place) / Double(group.count - 1) - 0.5) * reach
                bends[line.id] = settled(share, line, pair, a, b)
            }
        }
        return bends
    }

    /// `share` is for a line that goes from the first of the pair to the second.
    private mutating func settled(_ share: Double, _ line: Line, _ pair: [UUID], _ a: Point, _ b: Point) -> LineBend? {
        if let plate = plate(line.label, on: Self.curve(share, a, b)) { labels.append(plate) }
        return LineBend(line.from == pair[0] ? share : -share)
    }

    private static func curve(_ share: Double, _ a: Point, _ b: Point) -> [Point] {
        LineBend(share)?.curve(from: a, to: b)
            ?? (0...24).map { i in
                let t = Double(i) / 24
                return Point(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t)
            }
    }

    private func plate(_ label: String, on curve: [Point]) -> Rect? {
        guard !label.isEmpty else { return nil }
        let width = WordFit.width(of: label, size: 13) + 10
        let middle = curve[curve.count / 2]
        return Rect(x: middle.x - width / 2, y: middle.y - Self.labelHeight / 2, width: width, height: Self.labelHeight)
    }

    private func cost(of share: Double, _ line: Line, from a: Point, to b: Point, besides pair: [UUID]) -> Double {
        let curve = Self.curve(share, a, b)
        let area = curve.dropFirst().reduce(Rect(a, a)) { $0.union(Rect($1, $1)) }
        let plate = plate(line.label, on: curve)
        var cost = abs(share) * 4
        for id in ids where !pair.contains(id) {
            guard let box = boxes[id] else { continue }
            if area.isWithin(Self.clearance, of: box),
                curve.contains(where: { isOn($0, id, box.insetBy(-Self.clearance)) })
            {
                cost += 10
            }
            if let plate, plate.isWithin(2, of: box) { cost += 5 }
        }
        if let plate { cost += 3 * Double(labels.count { $0.isWithin(2, of: plate) }) }
        return cost
    }

    private func isOn(_ p: Point, _ id: UUID, _ box: Rect) -> Bool {
        round.contains(id) && box.width == box.height ? p.distance(to: box.center) < box.width / 2 : box.contains(p)
    }
}
