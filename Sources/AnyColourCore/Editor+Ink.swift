import Foundation

public extension Editor {
    // MARK: Scratch out

    /// If `stroke` is a scratch-out over something, erases what it covers as one step and returns `true`.
    /// The scratch itself is never added; a `false` result leaves the board untouched.
    @discardableResult
    func scratchOut(_ stroke: Stroke, minimumSize: Double) -> Bool {
        guard ScratchOut.isScratch(stroke, minimumSize: minimumSize) else { return false }
        let scribble = Scribble(stroke.boardPoints, margin: 0.15 * minimumSize)
        let before = revision
        // What is written on a note goes with it.
        let notes = Set(board.items.filter { $0.isNote && board.isEditable($0) && scribble.covers($0) }.map(\.id))
        let doomed = writing(on: notes)
        change { board in
            board.items = board.items.compactMap { item in
                guard board.isEditable(item) else { return item }
                guard case .ink(let strokes) = item.content else { return scribble.covers(item) ? nil : item }
                let kept = doomed.contains(item.id) ? [] : strokes.filter { !scribble.covers($0.boardPoints) }
                if kept.count == strokes.count { return item }
                var next = item
                next.content = .ink(kept)
                return kept.isEmpty ? nil : next
            }
        }
        forgetMissing()
        return revision != before
    }

    // MARK: Break apart

    /// Whether the selection has a drawing of several strokes or a shape of several outlines.
    var canBreakApart: Bool {
        selectedItems.contains { item in
            guard board.isEditable(item) else { return false }
            return switch item.content {
            case .ink(let strokes): strokes.count > 1
            case .shape(let shape): !shape.outlines.isEmpty
            default: false
            }
        }
    }

    /// Splits each selected drawing into its strokes, and each compound shape into its outlines.
    func breakApart() {
        var made: Set<UUID> = []
        change { board in
            board.items = board.items.flatMap { item in
                guard selection.contains(item.id), board.isEditable(item) else { return [item] }
                let pieces = item.pieces
                made.formUnion(pieces.map(\.id))
                return pieces.isEmpty ? [item] : pieces
            }
        }
        selection.formUnion(made)
    }

    // MARK: Join

    private var joinable: [Item] {
        selectedItems.filter { item in
            guard board.isEditable(item), case .ink = item.content else { return false }
            return true
        }
    }

    var canJoin: Bool { joinable.count > 1 }

    /// Merges the selected drawings into the front-most one, keeping the stacking order of their strokes.
    func joinInk() {
        let parts = joinable
        guard parts.count > 1, var result = parts.last else { return }
        result.content = .ink(parts.flatMap(\.strokes))
        let comments = parts.compactMap(\.meta.comment)
        let votes = parts.reduce(0) { $0 + ($1.meta.votes ?? 0) }
        result.meta.comment = comments.isEmpty ? nil : comments.joined(separator: "\n")
        result.meta.votes = votes == 0 ? nil : votes
        result.meta.link = result.meta.link ?? parts.lazy.compactMap(\.meta.link).first
        // Only part of it was on that note.
        if let note = note(of: result), parts.contains(where: { $0.meta.container != note.id }) {
            result.leaveHolder()
            result.meta.container = note.meta.container
        }
        let merged = Set(parts.map(\.id))
        change { board in
            board.items = board.items.compactMap { item in
                if item.id == result.id { return result }
                if merged.contains(item.id) { return nil }
                return item.retargeted(from: merged, to: result.id)
            }
        }
        selection = selection.subtracting(merged).union([result.id])
    }
}

/// The area a scratch-out was scribbled over.
private struct Scribble {
    let path: [Point]
    let hull: [Point]
    let box: Rect
    let sideways: Bool
    let margin: Double

    init(_ points: [Point], margin: Double) {
        path = points.resampled(count: 128)
        hull = Self.hull(points)
        box = points.dropFirst().reduce(Rect(points[0], points[0])) { $0.union(Rect($1, $1)) }
        let axis = ScratchOut.sweepAxis(points) ?? Point(x: 1, y: 0)
        sideways = abs(axis.x) >= abs(axis.y)
        self.margin = margin
    }

    /// Whether a drawn line is mostly under the scribble, or crossed by it again and again.
    func covers(_ line: [Point]) -> Bool {
        let samples = line.count > 1 ? line.resampled(count: 48) : line
        guard !samples.isEmpty else { return false }
        let edge = hull + hull.prefix(1)
        let inside = samples.count { $0.isInside(hull) || edge.distance(from: $0) <= margin }
        if Double(inside) >= 0.6 * Double(samples.count), samples.contains(where: { path.distance(from: $0) <= margin })
        {
            return true
        }
        let level = samples.count { p in
            sideways
                ? p.x >= box.minX - margin && p.x <= box.maxX + margin
                : p.y >= box.minY - margin && p.y <= box.maxY + margin
        }
        return Double(level) >= 0.7 * Double(samples.count) && crossings(samples) >= 3
    }

    /// Whether most of an item that is not ink lies within the scribble.
    func covers(_ item: Item) -> Bool {
        if case .connector(let line) = item.content { return covers(line.polyline) }
        let bounds = item.bounds
        guard bounds.width > 0, bounds.height > 0 else { return false }
        let x = max(0, min(bounds.maxX, box.maxX) - max(bounds.minX, box.minX)) / bounds.width
        let y = max(0, min(bounds.maxY, box.maxY) - max(bounds.minY, box.minY)) / bounds.height
        return (sideways ? x : y) >= 0.7 && (sideways ? y : x) >= 0.4
            && path.contains { item.isHit(at: $0, tolerance: 0) }
    }

    private func crossings(_ line: [Point]) -> Int {
        func side(_ a: Point, _ b: Point, _ p: Point) -> Bool { (b.x - a.x) * (p.y - a.y) > (b.y - a.y) * (p.x - a.x) }
        var total = 0
        for (a, b) in zip(path, path.dropFirst()) {
            total += zip(line, line.dropFirst()).count { c, d in
                side(a, b, c) != side(a, b, d) && side(c, d, a) != side(c, d, b)
            }
        }
        return total
    }

    /// Andrew's monotone chain.
    private static func hull(_ points: [Point]) -> [Point] {
        let sorted = points.sorted { ($0.x, $0.y) < ($1.x, $1.y) }
        func chain(_ input: some Sequence<Point>) -> [Point] {
            var result: [Point] = []
            for p in input {
                while result.count > 1 {
                    let a = result[result.count - 2]
                    let b = result[result.count - 1]
                    guard (b.x - a.x) * (p.y - a.y) - (b.y - a.y) * (p.x - a.x) <= 0 else { break }
                    result.removeLast()
                }
                result.append(p)
            }
            return result.dropLast()
        }
        return chain(sorted) + chain(sorted.reversed())
    }
}

private extension Item {
    var strokes: [Stroke] {
        guard case .ink(let strokes) = content else { return [] }
        return strokes
    }

    /// The separate items this one breaks into, or none. The first keeps the identity, so lines stay attached.
    var pieces: [Item] {
        let contents: [(content: Content, frame: Rect?)]
        switch content {
        case .ink(let strokes) where strokes.count > 1: contents = strokes.map { (.ink([$0]), nil) }
        case .shape(let shape): contents = shape.outlines.map { (.shape($0), $0.frame) }
        default: return []
        }
        return contents.enumerated().map { index, part in
            var piece = self
            piece.content = part.content
            if index > 0 {
                piece.id = UUID()
                piece.meta = ItemMeta(opacity: meta.opacity, layer: meta.layer)
                if isInk { piece.meta.container = meta.container }
                if case .shape(var shape) = piece.content {
                    shape.text = ""
                    piece.content = .shape(shape)
                }
            }
            // A turned shape's pieces keep their places around the original centre.
            if rotation != 0, let inner = part.frame {
                let centre = inner.center.rotated(by: rotation, around: frame.center)
                piece.frame = inner.offsetBy(centre - inner.center)
            }
            return piece
        }
    }

    func retargeted(from old: Set<UUID>, to new: UUID) -> Item {
        guard case .connector(var line) = content else { return self }
        if let id = line.start.item, old.contains(id) { line.start.item = new }
        if let id = line.end.item, old.contains(id) { line.end.item = new }
        // A line between two of the joined drawings cannot be attached to one item at both ends.
        if line.start.item == new, line.end.item == new { line.end.item = nil }
        var item = self
        item.content = .connector(line)
        return item
    }
}

private extension Shape {
    /// One custom shape for each outline of a compound shape, or none if it has only one.
    var outlines: [Shape] {
        guard kind == .custom, container != true, let path else { return [] }
        let upright = path.map { element in
            element.mapped { p in
                Point(x: flipHorizontal == true ? 1 - p.x : p.x, y: flipVertical == true ? 1 - p.y : p.y)
            }
        }
        let parts = upright.subpaths
        guard parts.count > 1 else { return [] }
        return parts.map { part in
            var unit = part.bounds
            var box = Rect(
                x: frame.x + unit.x * frame.width, y: frame.y + unit.y * frame.height,
                width: unit.width * frame.width, height: unit.height * frame.height)
            // A straight outline still needs a frame with some size, with the line across its middle.
            if box.width < 1 { (box.x, box.width, unit.x, unit.width) = (box.midX - 0.5, 1, unit.midX - 0.5, 1) }
            if box.height < 1 { (box.y, box.height, unit.y, unit.height) = (box.midY - 0.5, 1, unit.midY - 0.5, 1) }
            var result = self
            (result.frame, result.flipHorizontal, result.flipVertical) = (box, nil, nil)
            let normal = Rect(x: 0, y: 0, width: 1, height: 1)
            result.path = part.map { element in element.mapped { unit.map($0, to: normal) } }
            return result
        }
    }
}
