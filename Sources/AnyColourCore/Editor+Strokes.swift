import Foundation

public extension Editor {
    // MARK: Lasso

    /// Selects what a freehand loop surrounds: the drawings with every stroke inside it, and the other items whose
    /// centre is inside it. A grouped drawing counts as any other item does.
    func select(inside loop: [Point]) {
        guard loop.count > 2, let reach = loop.box else {
            selection = []
            return
        }
        let inside = index.positions(near: reach).filter { i in
            let (item, bounds) = (board.items[i], index.bounds[i])
            guard board.isEditable(item), bounds.intersects(reach) else { return false }
            if item.isContainer { return bounds.corners.allSatisfy { $0.isInside(loop) } }
            if item.group == nil, case .ink(let strokes) = item.content {
                return strokes.allSatisfy { $0.isSurrounded(by: loop) }
            }
            return bounds.center.isInside(loop)
        }
        selectWithGroups(inside)
    }

    /// Selects what a finished loop surrounds. Where it surrounds only some strokes of a drawing, those become a
    /// drawing of their own, just above the rest, and are selected. One undo step; nothing changes otherwise.
    func finishLasso(_ loop: [Point]) {
        select(inside: loop)
        guard loop.count > 2, let reach = loop.box else { return }
        var taken: Set<UUID> = []
        change { board in
            board.items = board.items.flatMap { item -> [Item] in
                guard item.group == nil, board.isEditable(item), case .ink(let strokes) = item.content,
                    strokes.count > 1, item.bounds.intersects(reach)
                else { return [item] }
                let inside = strokes.map { $0.isSurrounded(by: loop) }
                guard inside.contains(true), inside.contains(false) else { return [item] }
                var rest = item
                rest.content = .ink(zip(strokes, inside).filter { !$0.1 }.map(\.0))
                var part = Item(
                    content: .ink(zip(strokes, inside).filter(\.1).map(\.0)),
                    meta: ItemMeta(opacity: item.meta.opacity, layer: item.meta.layer))
                part.meta.container = item.meta.container
                taken.insert(part.id)
                return [rest, part]
            }
        }
        selection.formUnion(taken)
    }

    // MARK: Fill

    /// Whether a selected drawing closes round an area.
    var canFill: Bool {
        selectedItems.contains { board.isEditable($0) && $0.enclosure(.black) != nil }
    }

    /// Puts a shape of `color` behind each selected drawing that encloses an area, covering what it encloses.
    /// Filling the same drawing again changes the colour of the shape already there.
    func fill(_ color: RGBA) {
        change { board in
            for item in selectedItems where board.isEditable(item) {
                guard let shape = item.enclosure(color),
                    let index = board.items.firstIndex(where: { $0.id == item.id })
                else { continue }
                if index > 0, board.isEditable(board.items[index - 1]),
                    case .shape(var old) = board.items[index - 1].content, old.isSameOutline(as: shape)
                {
                    old.fill = color
                    board.items[index - 1].content = .shape(old)
                } else {
                    let meta = ItemMeta(layer: item.meta.layer)
                    board.items.insert(Item(content: .shape(shape), group: item.group, meta: meta), at: index)
                }
            }
        }
    }
}

extension Stroke {
    /// Whether most of the line is inside the loop: a loop drawn by hand often clips an end.
    func isSurrounded(by loop: [Point]) -> Bool {
        let line = boardPoints
        let samples = line.count > 1 ? line.resampled(count: 32) : line
        return !samples.isEmpty && Double(samples.count { $0.isInside(loop) }) >= 0.8 * Double(samples.count)
    }
}

private extension Item {
    /// A shape covering what this drawing encloses, or `nil` if its strokes close round no area.
    func enclosure(_ color: RGBA) -> Shape? {
        guard case .ink(let strokes) = content else { return nil }
        let loops = Outlines.loops(strokes.map(\.boardPoints))
        guard let box = loops.flatMap(\.self).box else { return nil }
        let unit = Rect(x: 0, y: 0, width: 1, height: 1)
        let path: [PathElement] = loops.flatMap { loop in
            loop.enumerated().map { index, point in
                let p = box.map(point, to: unit)
                return index == 0 ? PathElement.move(x: p.x, y: p.y) : PathElement.line(x: p.x, y: p.y)
            } + [PathElement.close]
        }
        return Shape(kind: .custom, frame: box, fill: color, path: path)
    }
}

private extension Shape {
    /// Whether this is the fill made earlier for the same drawing, allowing for rounding when both were moved.
    func isSameOutline(as other: Shape) -> Bool {
        kind == .custom && path?.count == other.path?.count
            && abs(frame.x - other.frame.x) < 0.5 && abs(frame.y - other.frame.y) < 0.5
            && abs(frame.width - other.frame.width) < 0.5 && abs(frame.height - other.frame.height) < 0.5
    }
}

/// The closed outlines a drawing makes: strokes that come back to where they began, alone or joined end to end.
private enum Outlines {
    private static let samples = 128
    /// Ends this close, or within this share of the size, meet.
    private static let smallestGap = 12.0
    private static let gapShare = 0.15
    private static let smallestArea = 100.0

    static func loops(_ lines: [[Point]]) -> [[Point]] {
        var found: [[Point]] = []
        var open: [[Point]] = []
        for line in lines where line.count > 1 {
            if let loop = loop(line) { found.append(loop) } else { open.append(line) }
        }
        while var chain = open.popLast() {
            var turned = false
            while true {
                if let index = continuation(of: chain, in: open), let end = chain.last {
                    let next = open.remove(at: index)
                    let forwards = next[0].distance(to: end) <= next[next.count - 1].distance(to: end)
                    chain += forwards ? next : next.reversed()
                    if let loop = loop(chain) {
                        found.append(loop)
                        break
                    }
                } else if turned {
                    break
                } else {
                    chain.reverse()
                    turned = true
                }
            }
        }
        return found
    }

    /// The open line with an end nearest the end of `chain`, if one is near enough.
    private static func continuation(of chain: [Point], in open: [[Point]]) -> Int? {
        guard let end = chain.last else { return nil }
        let length = chain.pathLength
        var best: (index: Int, gap: Double)?
        for (index, line) in open.enumerated() {
            let gap = min(line[0].distance(to: end), line[line.count - 1].distance(to: end))
            guard gap < best?.gap ?? .infinity,
                gap <= max(smallestGap, gapShare * min(length, line.pathLength))
            else { continue }
            best = (index, gap)
        }
        return best?.index
    }

    /// The closed part of a line that returns to where it began, perhaps running a little past it.
    private static func loop(_ line: [Point]) -> [Point]? {
        let points = line.resampled(count: samples)
        if let outline = overshot(points) { return encloses(outline) ? outline : nil }
        guard let first = points.first, let last = points.last, let box = points.box,
            first.distance(to: last) <= max(smallestGap, gapShare * hypot(box.width, box.height))
        else { return nil }
        return encloses(points) ? points : nil
    }

    /// Where the start of the line crosses its end, the loop between, without the tails.
    private static func overshot(_ points: [Point]) -> [Point]? {
        let quarter = points.count / 4
        for i in 0..<quarter {
            for j in (points.count - 1 - quarter..<points.count - 1).reversed() {
                if let p = crossing(points[i], points[i + 1], points[j], points[j + 1]) {
                    return [p] + points[(i + 1)...j]
                }
            }
        }
        return nil
    }

    private static func crossing(_ a: Point, _ b: Point, _ c: Point, _ d: Point) -> Point? {
        let (r, s, q) = (b - a, d - c, c - a)
        let denominator = r.x * s.y - r.y * s.x
        guard denominator != 0 else { return nil }
        let t = (q.x * s.y - q.y * s.x) / denominator
        let u = (q.x * r.y - q.y * r.x) / denominator
        guard (0...1).contains(t), (0...1).contains(u) else { return nil }
        return Point(x: a.x + r.x * t, y: a.y + r.y * t)
    }

    /// Whether the outline has some width to it, rather than being a line gone over again.
    private static func encloses(_ outline: [Point]) -> Bool {
        guard let box = outline.box else { return false }
        let centre = outline.centroid
        var area = 0.0
        for (a, b) in zip(outline, outline.dropFirst() + outline.prefix(1)) {
            let (u, v) = (a - centre, b - centre)
            area += abs(u.x * v.y - u.y * v.x) / 2
        }
        // Absurd coordinates from a damaged file overflow, and must not reach a saved shape.
        return area.isFinite && area >= max(smallestArea, 0.02 * (box.width * box.width + box.height * box.height))
    }
}

private extension [Point] {
    var box: Rect? {
        guard let first else { return nil }
        return dropFirst().reduce(Rect(first, first)) { $0.union(Rect($1, $1)) }
    }
}
