import Foundation

/// Keys that work on the board while nothing is being typed.
public enum CanvasKey: Equatable, Sendable {
    public enum Direction: CaseIterable, Sendable { case left, right, up, down }

    /// Plain, goes to the nearest item. With Option it nudges what is selected, and with Shift it nudges further.
    case arrow(Direction, shift: Bool, option: Bool)
    case enter, delete
    /// Goes along a line to its other end, or back.
    case follow(back: Bool)
}

/// The lines gone along, so that the way back is known.
struct LineTrail {
    struct Hop {
        let from: UUID
        let line: UUID
        let to: UUID
    }

    var hops: [Hop] = []
    /// The hop just taken back. Going on from there takes the next line.
    var undone: Hop?
}

public extension CanvasController {
    /// `view` is the part of the board in sight. Returns `false` when the key does nothing here.
    @discardableResult
    func press(_ key: CanvasKey, in view: Rect?) -> Bool {
        guard editingItem == nil else { return false }
        if isPickingWords { return pickWords(with: key) }
        if tool == .room { return pressRoom(key, in: view) }
        switch key {
        case .arrow(let direction, let shift, let option):
            return shift || option ? nudge(direction, by: shift ? 10 : 1) : step(direction, in: view)
        case .enter: return edit()
        case .delete:
            guard !editor.selection.isEmpty, !isReading else { return false }
            editor.delete()
            return true
        case .follow(let back): return follow(back: back)
        }
    }

    private func nudge(_ direction: CanvasKey.Direction, by distance: Double) -> Bool {
        guard !editor.selection.isEmpty, !isReading else { return false }
        let way = direction.way
        editor.move(by: Point(x: way.x * distance, y: way.y * distance))
        return true
    }

    /// Opens the one item selected, as a double-click on it would.
    private func edit() -> Bool {
        guard let item = editor.selectedItems.first, editor.selection.count == 1, editor.board.isEditable(item)
        else { return false }
        open(item)
        return editingItem != nil || activatedItem != nil || graphRequest != nil || sequenceRequest != nil
    }

    // MARK: From item to item

    /// Selects the nearest item that way; with nothing selected, the one nearest to the middle of `view`.
    private func step(_ direction: CanvasKey.Direction, in view: Rect?) -> Bool {
        guard tool == .select else { return false }
        let outline = editor.outline
        // Lines are gone along, not stepped on, unless they are attached to nothing.
        let stops = outline.rows.filter { row in
            row.position != nil && !editor.selection.contains(row.id)
                && (row.kind != .line || outline.route(of: row.id).isEmpty)
        }
        let boxes = stops.map { box(at: $0.position ?? 0) }
        let distances: [Double?]
        if let from = editor.selection.isEmpty ? nil : boxOfSelection {
            distances = boxes.map { direction.distance(from: from, to: $0) }
        } else {
            let middle = view?.center ?? .zero
            distances = boxes.map { $0.center.distance(to: middle) }
        }
        let nearest = distances.indices.compactMap { i in distances[i].map { (i, $0) } }.min { $0.1 < $1.1 }
        guard let nearest else { return false }
        editor.select(stops[nearest.0].id)
        return true
    }

    /// Where an item is met. A frame is met at its title, so that what is in it can be told from it.
    private func box(at position: Int) -> Rect {
        let item = editor.board.items[position]
        return item.isContainer ? FrameTitle.box(of: item, unit: unit) : editor.index.bounds[position]
    }

    private var boxOfSelection: Rect? {
        let boxes = editor.selectedPositions.map(box(at:))
        return boxes.first.map { boxes.dropFirst().reduce($0) { $0.union($1) } }
    }

    // MARK: Along lines

    private func follow(back: Bool) -> Bool {
        let outline = editor.outline
        guard let here = place(on: outline) else { return false }
        if case .connector(let line) = outline.item(here)?.content { return leave(line, back: back) }
        if back, let last = trail.hops.last, last.to == here, editor.item(last.from) != nil {
            trail.hops.removeLast()
            trail.undone = last
            editor.select(last.from)
            return true
        }
        let links = outline.links[here] ?? []
        let ways: [BoardOutline.Link.Way] = back ? [.comesFrom] : [.leadsTo, .joins]
        let wanted = links.filter { ways.contains($0.way) }
        let exits = wanted.isEmpty ? links : wanted
        guard !exits.isEmpty else { return false }
        var next = 0
        if !back, trail.undone?.from == here, let i = exits.firstIndex(where: { $0.line == trail.undone?.line }) {
            next = (i + 1) % exits.count
        }
        let hop = LineTrail.Hop(from: here, line: exits[next].line, to: exits[next].item)
        if back { trail = LineTrail() } else { trail = LineTrail(hops: trail.hops + [hop]) }
        editor.select(hop.to)
        return true
    }

    /// The item to go on from. Of a group, it is the one last come to, or else the first with a line.
    private func place(on outline: BoardOutline) -> UUID? {
        guard let row = outline.row(selected: editor.selection) else { return nil }
        guard row.kind == .group else { return row.id }
        let known = [trail.undone?.from, trail.hops.last?.to].compactMap(\.self)
        return known.first(where: editor.selection.contains)
            ?? editor.selectedItems.first { outline.links[$0.id] != nil }?.id
    }

    /// Goes from a line to what is at one of its ends.
    private func leave(_ line: Connector, back: Bool) -> Bool {
        let ends = [line.start.item, line.end.item]
        guard let id = (back ? ends : ends.reversed()).compactMap(\.self).first else { return false }
        editor.select(id)
        return true
    }
}

private extension CanvasKey.Direction {
    var way: Point {
        switch self {
        case .left: Point(x: -1, y: 0)
        case .right: Point(x: 1, y: 0)
        case .up: Point(x: 0, y: -1)
        case .down: Point(x: 0, y: 1)
        }
    }

    /// How far `other` is that way, or `nil` when it is not that way. What is straight ahead is nearer than what is to
    /// one side.
    func distance(from box: Rect, to other: Rect) -> Double? {
        let apart = other.center - box.center
        let isAcross = self == .left || self == .right
        let ahead = isAcross ? apart.x * way.x : apart.y * way.y
        let aside = abs(isAcross ? apart.y : apart.x)
        let gap =
            isAcross
            ? max(0, other.minY - box.maxY, box.minY - other.maxY)
            : max(0, other.minX - box.maxX, box.minX - other.maxX)
        guard ahead > 0, gap == 0 || aside <= 2 * ahead else { return nil }
        // The last part only decides between two that are as good.
        return ahead + 2 * gap + aside / 100
    }
}
