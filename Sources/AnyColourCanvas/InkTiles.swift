import AnyColourCore
import CoreGraphics
import Foundation

/// Pictures of ink, remembered while the ink in them stays the same: whole for a drawing that touches no other, and
/// cut into squares otherwise.
///
/// PencilKit takes about as long to draw one stroke as a screenful, so what is missing is drawn in as few pictures as
/// possible and then cut up.
@MainActor
final class InkTiles {
    struct Piece {
        var place: PixelRect
        var image: CGImage
    }

    struct Key: Hashable {
        /// The first drawing of the run that reaches into the square.
        var first: UUID
        /// `nil` for a picture of the whole drawing.
        var square: PixelRect?
    }

    private struct Tile {
        var source: [[Stroke]]
        /// `nil` where no stroke comes after all.
        var piece: Piece?
        var used: Int
        var bytes: Int { (piece?.place.area ?? 0) * 4 }
    }

    /// The longest side of a picture that is not cut up, in squares.
    private static let wholeLimit = 4

    let grid: PixelGrid
    private let side: Int
    /// Nothing is drawn outside it.
    private let edge: PixelRect?
    private let byteLimit: Int
    /// The colours to remember ink in.
    private let space: CGColorSpace
    private var tiles: [Key: Tile] = [:]
    private var bytes = 0
    private var clock = 0

    /// Remembers ink in squares of `side` pixels, up to `byteLimit`.
    init(grid: PixelGrid, side: Int, byteLimit: Int, space: CGColorSpace) {
        (self.grid, self.side, self.byteLimit, self.space, edge) = (grid, side, byteLimit, space, nil)
    }

    /// Draws `area` once, in squares only if it is enormous.
    init(grid: PixelGrid, once area: PixelRect) {
        (self.grid, side, byteLimit, edge) = (grid, InkBatch.exportSide, 0, area)
        space = CGColorSpaceCreateDeviceRGB()
    }

    /// The whole squares that `area` touches. Drawing it needs the ink of all of them.
    func coverage(of area: PixelRect) -> PixelRect {
        let whole = area.squares(side).scaled(side)
        return edge.map(whole.intersection) ?? whole
    }

    /// Pictures that together show the ink in `area`, for each run.
    func pieces(of runs: [InkRun], in area: PixelRect) -> [[Piece]] {
        clock += 1
        var missing: [InkBatch.Run] = []
        let found = runs.map { run in
            let wanted = members(of: run, in: area)
            var absent: Set<Key> = []
            for (key, source) in wanted where !reuse(key, for: source) {
                keep(Tile(source: source, piece: nil, used: clock), for: key)
                absent.insert(key)
            }
            if !absent.isEmpty { missing += outlines(run, absent) }
            return wanted
        }
        for batch in InkBatch.pack(missing, side: edge == nil ? InkBatch.largestSide : side) {
            batch.draw(on: grid, copyingTo: edge == nil ? space : nil) { key, piece in
                guard var tile = tiles[key] else { return }
                tile.piece = piece
                keep(tile, for: key)
            }
        }
        defer { trim() }
        return found.map { wanted in wanted.compactMap { key, source in piece(key, for: source) } }
    }

    /// How many of the first groups of runs can be drawn on one sheet, when nothing is remembered yet.
    func leading(_ groups: [[InkRun]], in area: PixelRect) -> Int {
        let outlined = groups.lazy.map { group in
            group.flatMap { self.outlines($0, Set(self.members(of: $0, in: area).keys)) }
        }
        return InkBatch.leading(outlined, in: area, side: side)
    }

    // MARK: Cutting up

    /// What goes into each picture that shows part of `area`.
    private func members(of run: InkRun, in area: PixelRect) -> [Key: [[Stroke]]] {
        if let part = run.parts.first, run.parts.count == 1, edge == nil {
            let box = grid.pixels(touching: part.extent)
            if !box.intersects(area) { return [:] }
            if max(box.width, box.height) <= Self.wholeLimit * side { return [Key(first: part.id): [part.strokes]] }
        }
        let squares = area.squares(side)
        var found: [PixelRect: (first: UUID, source: [[Stroke]])] = [:]
        for part in run.parts {
            for square in grid.pixels(touching: part.extent).squares(side).intersection(squares).cells {
                found[square, default: (part.id, [])].source.append(part.strokes)
            }
        }
        return Dictionary(uniqueKeysWithValues: found.map { (Key(first: $1.first, square: $0), $1.source) })
    }

    /// What PencilKit has to draw for the absent pictures of a run.
    private func outlines(_ run: InkRun, _ absent: Set<Key>) -> [InkBatch.Run] {
        // Squares of the largest size are drawn one at a time.
        if edge != nil { return absent.map { outline(run, [$0.square ?? .empty: $0]) } }
        if let key = absent.first, key.square == nil { return [outline(run, whole: key)] }
        return [outline(run, Dictionary(uniqueKeysWithValues: absent.map { ($0.square ?? .empty, $0) }))]
    }

    private func outline(_ run: InkRun, whole key: Key) -> InkBatch.Run {
        let strokes = run.parts.flatMap(\.strokes).map { (stroke: $0, box: grid.pixels(touching: $0.inkBounds)) }
        return InkBatch.Run(strokes: strokes, places: [key: strokes.reduce(.empty) { $0.union($1.box) }])
    }

    /// The strokes that reach into the absent squares, and how much of each square they take up.
    private func outline(_ run: InkRun, _ absent: [PixelRect: Key]) -> InkBatch.Run {
        var result = InkBatch.Run()
        let reach = absent.keys.reduce(PixelRect.empty) { $0.union($1) }
        func squares(_ box: PixelRect) -> [(square: PixelRect, key: Key)] {
            box.squares(side).intersection(reach).cells.compactMap { square in absent[square].map { (square, $0) } }
        }
        for part in run.parts where !squares(grid.pixels(touching: part.extent)).isEmpty {
            for stroke in part.strokes {
                let box = grid.pixels(touching: stroke.inkBounds)
                var isNeeded = false
                for (square, key) in squares(box) {
                    let inside = square.scaled(side).intersection(edge.map(box.intersection) ?? box)
                    if inside.isEmpty { continue }
                    isNeeded = true
                    result.places[key] = result.places[key]?.union(inside) ?? inside
                }
                if isNeeded { result.strokes.append((stroke, box)) }
            }
        }
        return result
    }

    // MARK: Remembering

    /// Whether the picture remembered for `key` still shows `source`, if need be at another place.
    private func reuse(_ key: Key, for source: [[Stroke]]) -> Bool {
        guard let tile = tiles[key], shift(tile, to: source, whole: key.square == nil) != nil else { return false }
        tiles[key]?.used = clock
        return true
    }

    private func piece(_ key: Key, for source: [[Stroke]]) -> Piece? {
        guard let tile = tiles[key], var piece = tile.piece else { return nil }
        guard let shift = shift(tile, to: source, whole: key.square == nil) else { return nil }
        piece.place = piece.place.moved(right: shift.x, down: shift.y)
        return piece
    }

    /// How far the ink has moved since its picture was made, or `nil` if it needs a new one. Moved by whole pixels,
    /// ink looks exactly the same.
    private func shift(_ tile: Tile, to source: [[Stroke]], whole: Bool) -> (x: Int, y: Int)? {
        if tile.source == source { return (0, 0) }
        let (old, new) = (tile.source.joined(), source.joined())
        guard whole, old.count == new.count, let a = old.first?.transform, let b = new.first?.transform else {
            return nil
        }
        let move = Point(x: b.tx - a.tx, y: b.ty - a.ty)
        guard zip(old, new).allSatisfy({ $0.isMoved(by: move, to: $1) }),
            let x = Int(nearly: move.x * grid.scale), let y = Int(nearly: move.y * grid.scale)
        else { return nil }
        return (x, y)
    }

    private func keep(_ tile: Tile, for key: Key) {
        bytes += tile.bytes - (tiles[key]?.bytes ?? 0)
        tiles[key] = tile
    }

    /// Forgets what has gone unused longest, but never what the present frame shows.
    private func trim() {
        guard bytes > byteLimit else { return }
        for (key, tile) in tiles.filter({ $0.value.used < clock }).sorted(by: { $0.value.used < $1.value.used }) {
            if bytes <= byteLimit { return }
            bytes -= tile.bytes
            tiles[key] = nil
        }
    }
}

private extension Int {
    /// A whole number of pixels, give or take what nobody can see.
    init?(nearly value: Double) {
        guard abs(value) < 1e9, abs(value - value.rounded()) < 0.01 else { return nil }
        self.init(value.rounded())
    }
}

private extension Stroke {
    /// Whether `other` is this stroke moved by `move`, but for rounding.
    func isMoved(by move: Point, to other: Self) -> Bool {
        let (t, u) = (transform, other.transform)
        guard abs(t.tx + move.x - u.tx) < 1e-6, abs(t.ty + move.y - u.ty) < 1e-6 else { return false }
        var moved = self
        (moved.transform.tx, moved.transform.ty) = (u.tx, u.ty)
        return moved == other
    }
}
