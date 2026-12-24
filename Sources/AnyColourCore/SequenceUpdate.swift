import Foundation

/// Works out what becomes of each part of a diagram on a board when the diagram changes.
struct SequenceUpdate {
    /// A part of the new diagram and what it was before.
    private struct Match {
        let piece: SequencePiece
        /// The identifier it gets; `nil` for what was deleted by hand and stays so.
        let id: UUID?
        var was: SequencePiece?
        var now: Item?
    }

    private let old: SequenceOnBoard
    private let isTidied: Bool
    private let matches: [Match]
    /// New places and looks of parts that are there already, by identifier.
    private var changed: [UUID: Item] = [:]
    /// New parts, by what they come after.
    private var added: [UUID: [Item]] = [:]
    /// Where parts were and where they are now.
    private var steps: [(from: Rect, to: Rect)] = []

    init(_ old: SequenceOnBoard, to next: SequenceDiagram, _ theme: SequenceTheme, isTidied: Bool) {
        (self.old, self.isTidied) = (old, isTidied)
        matches = SequenceMaker.pieces(next, theme).map { piece in
            guard let key = old.oldKey(of: piece.key, in: next), let was = old.made[key] else {
                return Match(piece: piece, id: UUID())
            }
            let now = old.now[key]
            return Match(piece: piece, id: now?.id ?? (isTidied ? UUID() : nil), was: was, now: now)
        }
        place()
        if let frame = matches.first { changed[old.frame] = framed(frame, SequenceSource(next, theme)) }
    }

    private mutating func place() {
        let ids = Dictionary(matches.map { ($0.piece.key, $0.id) }) { first, _ in first }
        let layer = old.now[SequencePiece.frameKey]?.meta.layer
        var last = old.frame
        for match in matches.dropFirst() {
            guard let id = match.id else { continue }
            let made = SequenceMerge.put(match.piece, nil, old.corner)
            var item = Item(id: id, content: made.content, meta: ItemMeta(layer: layer))
            if let now = match.now, let was = match.was { item = updated(now, was, to: made) }
            item.meta.container = old.frame
            item.meta.part = part(match.piece)
            if case .connector(var line) = item.content, let anchor = match.piece.anchor, isTidied || match.now == nil {
                line.start.item = ids[anchor].flatMap(\.self)
                item.content = .connector(line)
            }
            if match.now == nil {
                added[last, default: []].append(item)
            } else {
                changed[id] = item
                last = id
            }
        }
    }

    private func part(_ piece: SequencePiece) -> SequencePart {
        SequencePart(key: piece.key, place: Item(content: piece.content).frame, about: piece.about)
    }

    private mutating func updated(_ now: Item, _ was: SequencePiece, to made: Item) -> Item {
        let before = SequenceMerge.put(was, now.meta.part, old.corner)
        steps.append((before.frame, made.frame))
        var item = now
        if isTidied {
            (item.content, item.rotation) = (made.content, 0)
            return item
        }
        item.content = SequenceMerge.merged(made.content, now.content, from: was.content)
        return SequenceMerge.isMoved(now, was, old.corner) ? SequenceMerge.moved(item, now, from: before) : item
    }

    /// The frame, with room for everything. One that was resized gets no smaller.
    private func framed(_ match: Match, _ source: SequenceSource) -> Item? {
        guard var frame = old.now[SequencePiece.frameKey], let was = match.was else { return nil }
        let made = SequenceMerge.put(match.piece, nil, old.corner)
        let hasMoved = SequenceMerge.isMoved(frame, was, old.corner)
        var area = hasMoved && !isTidied ? made.frame.union(frame.frame) : made.frame
        for item in changed.values where !area.encloses(item.bounds) {
            area = area.union(item.bounds.insetBy(-SequenceSize.padding / 2))
        }
        frame.content = isTidied ? made.content : SequenceMerge.merged(made.content, frame.content, from: was.content)
        if case .shape(var shape) = frame.content {
            (shape.frame, shape.sequence) = (area, source)
            frame.content = .shape(shape)
        }
        frame.meta.part = part(match.piece)
        return frame
    }

    // MARK: On the board

    func apply(to board: inout Board) {
        let known = Set(old.now.values.map(\.id))
        var result: [Item] = []
        result.reserveCapacity(board.items.count + matches.count)
        for item in board.items {
            if let next = changed[item.id] {
                result.append(next)
            } else if known.contains(item.id) {
                continue
            } else if item.meta.container == old.frame {
                var next = item
                next.frame = next.frame.offsetBy(shift(near: item.bounds.center))
                result.append(next)
            } else {
                result.append(item)
            }
            result += added[item.id] ?? []
        }
        board.items = result
    }

    /// How far the part nearest to a point has moved, for what somebody has put beside it.
    private func shift(near place: Point) -> Point {
        func distance(_ box: Rect) -> Double {
            let nearest = Point(x: min(max(place.x, box.minX), box.maxX), y: min(max(place.y, box.minY), box.maxY))
            // Of several that it lies on, such as a block and an arrow in it, the smaller one is meant.
            return nearest.distance(to: place) + 1e-3 * box.center.distance(to: place)
        }
        guard let step = steps.min(by: { distance($0.from) < distance($1.from) }) else { return .zero }
        return Point(x: step.to.x - step.from.x, y: step.to.y - step.from.y)
    }
}
