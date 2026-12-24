import Foundation

/// Sets boxes joined by arrows out in layers, so that arrows go one way: down, or whichever way `direction` says.
struct LayeredLayout {
    typealias Direction = MermaidFlowchart.Direction

    private static let gap = 40.0
    private static let sweeps = 12

    /// Where each box goes. They begin at the origin and never overlap.
    let frames: [Rect]
    /// The size of it all.
    let size: Rect

    private let boxes: [Rect]
    /// Between layers, along the arrows.
    private let layerGap: Double

    /// Only the sizes of `boxes` count. `edges` are pairs of places in it.
    init(_ boxes: [Rect], edges: [(from: Int, to: Int)], direction: Direction, layerGap: Double) {
        self.layerGap = layerGap
        let isSideways = direction == .right || direction == .left
        // Everything is worked out as if arrows went down.
        self.boxes = boxes.map { isSideways ? Rect(x: 0, y: 0, width: $0.height, height: $0.width) : $0 }
        let forward = Self.withoutCycles(edges.filter { $0.from != $0.to }, count: boxes.count)
        let layers = Self.layers(forward, count: boxes.count)
        var near = [[Int]](repeating: [], count: boxes.count)
        for (from, to) in forward {
            near[from].append(to)
            near[to].append(from)
        }
        let middles = Self.middles(of: self.boxes, in: layers, near)
        let placed = Self.place(self.boxes, middles, layers, layerGap)
        let (width, height) = (placed.map(\.maxX).max() ?? 0, placed.map(\.maxY).max() ?? 0)
        frames = placed.map { box in
            let y = direction == .up || direction == .left ? height - box.maxY : box.y
            return isSideways
                ? Rect(x: y, y: box.x, width: box.height, height: box.width)
                : Rect(x: box.x, y: y, width: box.width, height: box.height)
        }
        size = Rect(x: 0, y: 0, width: isSideways ? height : width, height: isSideways ? width : height)
    }

    // MARK: Layers

    /// The same edges, with those that close a circle turned round.
    private static func withoutCycles(_ edges: [(from: Int, to: Int)], count: Int) -> [(from: Int, to: Int)] {
        var next = [[Int]](repeating: [], count: count)
        for edge in edges { next[edge.from].append(edge.to) }
        // 0 is new, 1 is on the way here, and 2 is done.
        var state = [Int](repeating: 0, count: count)
        var backwards = Set<[Int]>()
        for start in 0..<count where state[start] == 0 {
            var path = [(node: start, at: 0)]
            state[start] = 1
            while let (node, at) = path.last {
                guard at < next[node].count else {
                    state[node] = 2
                    path.removeLast()
                    continue
                }
                path[path.count - 1].at += 1
                let child = next[node][at]
                if state[child] == 1 { backwards.insert([node, child]) }
                if state[child] == 0 {
                    state[child] = 1
                    path.append((child, 0))
                }
            }
        }
        return edges.map { backwards.contains([$0.from, $0.to]) ? ($0.to, $0.from) : $0 }
    }

    /// The boxes of each layer. Each is one below the lowest that leads to it.
    private static func layers(_ edges: [(from: Int, to: Int)], count: Int) -> [[Int]] {
        var next = [[Int]](repeating: [], count: count)
        var waiting = [Int](repeating: 0, count: count)
        for (from, to) in edges {
            next[from].append(to)
            waiting[to] += 1
        }
        var depth = [Int](repeating: 0, count: count)
        var ready = (0..<count).filter { waiting[$0] == 0 }
        var at = 0
        while at < ready.count {
            for child in next[ready[at]] {
                depth[child] = max(depth[child], depth[ready[at]] + 1)
                waiting[child] -= 1
                if waiting[child] == 0 { ready.append(child) }
            }
            at += 1
        }
        var layers = [[Int]](repeating: [], count: (depth.max() ?? -1) + 1)
        for node in 0..<count { layers[depth[node]].append(node) }
        return layers
    }

    // MARK: Places

    /// Boxes that touch, and so move as one.
    private struct Block {
        /// Where the first begins.
        var start: Double
        var width: Double
        var members: [Int]
        var count: Double { Double(members.count) }
    }

    /// The middle of each box across the arrows: near those it is joined to, and in an order with few crossings.
    private static func middles(of boxes: [Rect], in layers: [[Int]], _ near: [[Int]]) -> [Double] {
        var middles = [Double](repeating: 0, count: boxes.count)
        for layer in layers { spread(layer, of: boxes, &middles) { _ in nil } }
        for sweep in 0..<sweeps {
            for layer in sweep.isMultiple(of: 2) ? layers : layers.reversed() {
                let wanted = Dictionary(
                    uniqueKeysWithValues: layer.map { node in
                        let around = near[node]
                        let sum = around.reduce(0) { $0 + middles[$1] }
                        return (node, around.isEmpty ? middles[node] : sum / Double(around.count))
                    })
                // Those that want the same place stay as they were.
                let order = layer.enumerated().sorted {
                    (wanted[$0.element] ?? 0, middles[$0.element], $0.offset)
                        < (wanted[$1.element] ?? 0, middles[$1.element], $1.offset)
                }
                spread(order.map(\.element), of: boxes, &middles) { wanted[$0] }
            }
        }
        return middles
    }

    /// Puts boxes side by side in this order, each as near as it can be to where it wants to be.
    private static func spread(
        _ layer: [Int], of boxes: [Rect], _ middles: inout [Double], wanted: (Int) -> Double?
    ) {
        var blocks: [Block] = []
        for node in layer {
            let width = boxes[node].width + gap
            let start = wanted(node).map { $0 - width / 2 } ?? blocks.last.map { $0.start + $0.width } ?? 0
            var block = Block(start: start, width: width, members: [node])
            while let last = blocks.last, last.start + last.width > block.start {
                let count = last.count + block.count
                // What suits all of them best on the whole.
                let shared = (last.start * last.count + (block.start - last.width) * block.count) / count
                block = Block(start: shared, width: last.width + block.width, members: last.members + block.members)
                blocks.removeLast()
            }
            blocks.append(block)
        }
        for block in blocks {
            var x = block.start
            for node in block.members {
                let width = boxes[node].width + gap
                middles[node] = x + width / 2
                x += width
            }
        }
    }

    private static func place(
        _ boxes: [Rect], _ middles: [Double], _ layers: [[Int]], _ layerGap: Double
    ) -> [Rect] {
        let left = zip(boxes, middles).map { $1 - $0.width / 2 }.min() ?? 0
        var (placed, top) = (boxes, 0.0)
        for layer in layers {
            let height = layer.map { boxes[$0].height }.max() ?? 0
            for node in layer {
                placed[node].x = middles[node] - boxes[node].width / 2 - left
                placed[node].y = top + (height - boxes[node].height) / 2
            }
            top += height + layerGap
        }
        return placed
    }
}
