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
}

public enum Handle: CaseIterable, Sendable {
    case topLeft, topRight, bottomLeft, bottomRight

    public func point(in r: Rect) -> Point {
        switch self {
        case .topLeft: Point(x: r.minX, y: r.minY)
        case .topRight: Point(x: r.maxX, y: r.minY)
        case .bottomLeft: Point(x: r.minX, y: r.maxY)
        case .bottomRight: Point(x: r.maxX, y: r.maxY)
        }
    }

    var opposite: Self {
        switch self {
        case .topLeft: .bottomRight
        case .topRight: .bottomLeft
        case .bottomLeft: .topRight
        case .bottomRight: .topLeft
        }
    }
}
