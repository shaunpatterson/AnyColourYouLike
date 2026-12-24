import Foundation

/// Where somebody was on each board when they left it. It is theirs and this device's, so it is not in the board.
public struct BoardPlaces: Codable, Equatable, Sendable {
    /// Not the corner, as the window may have another size next time.
    private struct Place: Codable, Equatable, Sendable {
        var middle: Point
        var zoom: Double
        /// When they left, counted up from one board to the next.
        var turn: Int
    }

    private static let limit = 1_000
    /// Nothing is ever this far out, and a file with larger numbers is taken for damaged.
    private static let furthest = 1e9
    /// Nobody gets that far, but a damaged file may say so.
    private static let lastTurn = 1_000_000_000
    private var places: [UUID: Place] = [:]

    public init() {
        // Nobody has been anywhere yet.
    }

    /// Notes what can be seen of a board. Forgets the board that was left longest ago when there are too many.
    public mutating func leave(_ id: UUID, _ viewport: Viewport, viewWidth: Double, viewHeight: Double) {
        let middle = viewport.toBoard(Point(x: viewWidth / 2, y: viewHeight / 2))
        guard abs(middle.x) <= Self.furthest, abs(middle.y) <= Self.furthest else { return }
        if let last = places[id], last.middle == middle, last.zoom == viewport.zoom { return }
        let turn = min(places.values.map(\.turn).max() ?? 0, Self.lastTurn) + 1
        places[id] = Place(middle: middle, zoom: viewport.zoom, turn: turn)
        if places.count > Self.limit, let oldest = places.min(by: { $0.value.turn < $1.value.turn }) {
            places[oldest.key] = nil
        }
    }

    /// What to show of the board now. `nil` for a board that is new here, or when nothing would be there to see: it may
    /// have been changed elsewhere since.
    public func viewport(for board: Board, viewWidth: Double, viewHeight: Double) -> Viewport? {
        guard let place = places[board.id], Viewport.zoomRange.contains(place.zoom) else { return nil }
        let origin = Point(
            x: place.middle.x - viewWidth / 2 / place.zoom, y: place.middle.y - viewHeight / 2 / place.zoom)
        let seen = Rect(x: origin.x, y: origin.y, width: viewWidth / place.zoom, height: viewHeight / place.zoom)
        guard board.visibleItems.contains(where: { $0.bounds.intersects(seen) }) else { return nil }
        return Viewport(origin: origin, zoom: place.zoom)
    }

    public mutating func forget(_ id: UUID) { places[id] = nil }
}
