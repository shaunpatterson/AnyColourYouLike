import Foundation

/// Maps between board coordinates and view coordinates.
public struct Viewport: Equatable, Sendable {
    public static let zoomRange = 0.05...8.0

    /// Board point shown at the view's top-left corner.
    public var origin: Point
    public var zoom: Double

    public init(origin: Point = .zero, zoom: Double = 1) {
        (self.origin, self.zoom) = (origin, zoom)
    }

    public func toBoard(_ p: Point) -> Point { Point(x: origin.x + p.x / zoom, y: origin.y + p.y / zoom) }
    public func toView(_ p: Point) -> Point { Point(x: (p.x - origin.x) * zoom, y: (p.y - origin.y) * zoom) }

    /// Zooms while keeping the board point under `anchor` still.
    public mutating func zoom(by factor: Double, at anchor: Point) {
        let fixed = toBoard(anchor)
        zoom = min(Self.zoomRange.upperBound, max(Self.zoomRange.lowerBound, zoom * factor))
        origin = Point(x: fixed.x - anchor.x / zoom, y: fixed.y - anchor.y / zoom)
    }

    /// Scrolls by a distance measured in view points.
    public mutating func pan(by delta: Point) {
        origin = Point(x: origin.x - delta.x / zoom, y: origin.y - delta.y / zoom)
    }

    /// Scrolls no further than it takes to see `rect`, keeping the zoom. What does not fit is shown from its top left.
    public mutating func bringIntoView(_ rect: Rect, viewWidth: Double, viewHeight: Double) {
        let margin = min(48, viewWidth / 8, viewHeight / 8)
        func offset(from low: Double, to high: Double, room: Double) -> Double {
            if low < margin || high - low > room - 2 * margin { return margin - low }
            return min(0, room - margin - high)
        }
        let (a, b) = (toView(Point(x: rect.minX, y: rect.minY)), toView(Point(x: rect.maxX, y: rect.maxY)))
        pan(by: Point(x: offset(from: a.x, to: b.x, room: viewWidth), y: offset(from: a.y, to: b.y, room: viewHeight)))
    }

    public mutating func show(_ rect: Rect, viewWidth: Double, viewHeight: Double) {
        guard rect.width > 0, rect.height > 0, viewWidth > 0, viewHeight > 0 else { return }
        let fit = min(viewWidth / rect.width, viewHeight / rect.height)
        zoom = min(Self.zoomRange.upperBound, max(Self.zoomRange.lowerBound, fit))
        origin = Point(x: rect.midX - viewWidth / 2 / zoom, y: rect.midY - viewHeight / 2 / zoom)
    }
}

public enum Tool: Equatable, Sendable {
    case select
    case hand
    case pen
    case eraser
    case shape(Shape.Kind)
    case sticky
    case text
    case connector(arrow: Bool)
    /// A titled region that holds items.
    case frame
    /// Selects what a freehand loop surrounds.
    case lasso
    /// A pointer whose trail is never saved.
    case laser
    /// Moves everything beyond a line away from the rest, or back.
    case room
}

public enum Handle: CaseIterable, Sendable {
    case topLeft, topRight, bottomLeft, bottomRight
    case top, bottom, left, right

    /// Position on the box as fractions of its width and height.
    private var unit: Point {
        switch self {
        case .topLeft: Point(x: 0, y: 0)
        case .topRight: Point(x: 1, y: 0)
        case .bottomLeft: Point(x: 0, y: 1)
        case .bottomRight: Point(x: 1, y: 1)
        case .top: Point(x: 0.5, y: 0)
        case .bottom: Point(x: 0.5, y: 1)
        case .left: Point(x: 0, y: 0.5)
        case .right: Point(x: 1, y: 0.5)
        }
    }

    public func point(in r: Rect) -> Point { Point(x: r.minX + unit.x * r.width, y: r.minY + unit.y * r.height) }

    /// The box after this handle is dragged to `p`: the opposite side or corner stays put.
    func resized(_ r: Rect, to p: Point, keepingAspect: Bool) -> Rect {
        let anchor = Point(x: r.minX + (1 - unit.x) * r.width, y: r.minY + (1 - unit.y) * r.height)
        switch self {
        case .top, .bottom: return Rect(Point(x: r.minX, y: p.y), Point(x: r.maxX, y: anchor.y))
        case .left, .right: return Rect(Point(x: p.x, y: r.minY), Point(x: anchor.x, y: r.maxY))
        default:
            guard keepingAspect, r.width > 0, r.height > 0 else { return Rect(anchor, p) }
            let scale = max(abs(p.x - anchor.x) / r.width, abs(p.y - anchor.y) / r.height)
            let corner = Point(
                x: anchor.x + (p.x < anchor.x ? -r.width : r.width) * scale,
                y: anchor.y + (p.y < anchor.y ? -r.height : r.height) * scale)
            return Rect(anchor, corner)
        }
    }
}
