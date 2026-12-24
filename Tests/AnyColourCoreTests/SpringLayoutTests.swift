import Foundation
import Testing

@testable import AnyColourCore

@Suite struct SpringLayoutTests {
    private typealias Node = SpringLayout.Node
    private typealias Edge = SpringLayout.Edge

    private func nodes(_ count: Int, _ side: Double = 100) -> [Node] {
        [Node](repeating: Node(box: Rect(x: 0, y: 0, width: side, height: side)), count: count)
    }

    /// A tree with some lines across it.
    private func web(_ count: Int) -> [Edge] {
        (1..<count).map { Edge(from: $0, to: $0 / 3) }
            + (1..<(count / 4)).map { Edge(from: $0 * 3, to: $0 * 37 % count) }
    }

    private func overlaps(_ nodes: [Node], _ places: [Point]) -> Int {
        let boxes = zip(nodes, places).map { $0.box.centred(at: $1) }
        return boxes.indices.reduce(0) { sum, i in sum + boxes[(i + 1)...].count { $0.isWithin(0, of: boxes[i]) } }
    }

    private func crossings(_ edges: [Edge], _ p: [Point]) -> Int {
        func side(_ a: Point, _ b: Point, _ c: Point) -> Bool { (b.x - a.x) * (c.y - a.y) > (b.y - a.y) * (c.x - a.x) }
        return edges.indices.reduce(0) { sum, i in
            let (a, b) = (edges[i].from, edges[i].to)
            return sum
                + edges[(i + 1)...].count { other in
                    let (c, d) = (other.from, other.to)
                    return Set([a, b, c, d]).count == 4 && side(p[a], p[b], p[c]) != side(p[a], p[b], p[d])
                        && side(p[c], p[d], p[a]) != side(p[c], p[d], p[b])
                }
        }
    }

    @Test(arguments: [1, 2, 7, 40, 200])
    func nothingLiesOnAnythingAndItAlwaysComesOutTheSame(count: Int) {
        let (nodes, edges) = (nodes(count), count > 4 ? web(count) : [Edge(from: 0, to: count - 1)])
        let first = SpringLayout(nodes, edges).places
        #expect(overlaps(nodes, first) == 0)
        #expect(first == SpringLayout(nodes, edges).places)
        #expect(first.allSatisfy { $0.x.isFinite && $0.y.isFinite })
    }

    @Test func aTreeAndACircleHaveNoCrossings() {
        let tree = (1..<16).map { Edge(from: ($0 - 1) / 3, to: $0) }
        #expect(crossings(tree, SpringLayout(nodes(16), tree).places) == 0)
        let circle = (0..<9).map { Edge(from: $0, to: ($0 + 1) % 9) }
        #expect(crossings(circle, SpringLayout(nodes(9), circle).places) == 0)
    }

    @Test func linesHaveRoomForTheirWords() {
        let edges = [Edge(from: 0, to: 1, label: 160), Edge(from: 1, to: 2), Edge(from: 2, to: 0)]
        let places = SpringLayout(nodes(3), edges).places
        #expect(places[0].distance(to: places[1]) > 100 + 190)
    }

    @Test func whatIsFixedStaysAndTheRestGoesRoundIt() {
        var all = nodes(12)
        for (i, corner) in [(0, 0.0), (5, 300)] {
            all[i].box = Rect(x: corner, y: 40, width: 100, height: 100)
            all[i].isFixed = true
        }
        let places = SpringLayout(all, web(12)).places
        #expect(places[0] == Point(x: 50, y: 90) && places[5] == Point(x: 350, y: 90))
        #expect(overlaps(all, places) == 0)
    }

    @Test func partsThatAreNotJoinedLieBesideEachOther() {
        let edges = [Edge(from: 0, to: 1), Edge(from: 1, to: 2), Edge(from: 3, to: 4), Edge(from: 4, to: 5)]
        let places = SpringLayout(nodes(7), edges).places
        func area(_ part: Range<Int>) -> Rect {
            part.dropFirst().reduce(Rect(places[part.lowerBound], places[part.lowerBound])) {
                $0.union(Rect(places[$1], places[$1]))
            }
        }
        #expect(!area(0..<3).isWithin(100, of: area(3..<6)) && !area(0..<3).isWithin(100, of: area(6..<7)))
    }

    @Test func setOutTwiceItHardlyMoves() {
        var all = nodes(16)
        let edges = (1..<16).map { Edge(from: ($0 - 1) / 3, to: $0) }
        let first = SpringLayout(all, edges).places
        for i in all.indices { (all[i].box, all[i].isPlaced) = (all[i].box.centred(at: first[i]), true) }
        let second = SpringLayout(all, edges).places
        #expect(zip(first, second).allSatisfy { $0.distance(to: $1) < 30 })
    }
}
