import Foundation

public extension Shape.Kind {
    /// The corners of those that have only straight sides, in unit coordinates of the frame.
    var corners: [Point]? {
        let places: [(Double, Double)]
        switch self {
        case .rectangle: places = [(0, 0), (1, 0), (1, 1), (0, 1)]
        case .triangle: places = [(0.5, 0), (1, 1), (0, 1)]
        case .rightTriangle: places = [(0, 0), (1, 1), (0, 1)]
        case .diamond: places = [(0.5, 0), (1, 0.5), (0.5, 1), (0, 0.5)]
        case .pentagon: return Self.regular(5, inner: 1)
        case .hexagon: return Self.regular(6, inner: 1)
        case .octagon: return Self.regular(8, inner: 1)
        case .star: return Self.regular(5, inner: 0.45)
        case .arrowRight: places = [(0, 0.3), (0.6, 0.3), (0.6, 0), (1, 0.5), (0.6, 1), (0.6, 0.7), (0, 0.7)]
        case .arrowLeft: places = [(1, 0.3), (0.4, 0.3), (0.4, 0), (0, 0.5), (0.4, 1), (0.4, 0.7), (1, 0.7)]
        case .doubleArrow:
            places = [
                (0, 0.5), (0.3, 0), (0.3, 0.3), (0.7, 0.3), (0.7, 0), (1, 0.5), (0.7, 1), (0.7, 0.7), (0.3, 0.7),
                (0.3, 1),
            ]
        case .speechBubble: places = [(0, 0), (1, 0), (1, 0.75), (0.4, 0.75), (0.15, 1), (0.2, 0.75), (0, 0.75)]
        case .plus:
            places = [
                (0.35, 0), (0.65, 0), (0.65, 0.35), (1, 0.35), (1, 0.65), (0.65, 0.65), (0.65, 1), (0.35, 1),
                (0.35, 0.65), (0, 0.65), (0, 0.35), (0.35, 0.35),
            ]
        case .parallelogram: places = [(0.25, 0), (1, 0), (0.75, 1), (0, 1)]
        case .trapezoid: places = [(0.2, 0), (0.8, 0), (1, 1), (0, 1)]
        case .roundedRectangle, .ellipse, .heart, .custom: return nil
        }
        return places.map { Point(x: $0.0, y: $0.1) }
    }

    private static func regular(_ sides: Int, inner: Double) -> [Point] {
        let count = inner < 1 ? sides * 2 : sides
        return (0..<count).map { i in
            let angle = Double(i) / Double(count) * 2 * .pi - .pi / 2
            let radius = i.isMultiple(of: 2) || inner == 1 ? 0.5 : 0.5 * inner
            return Point(x: 0.5 + radius * cos(angle), y: 0.5 + radius * sin(angle))
        }
    }

    static let heartOutline: [PathElement] = [
        .move(x: 0.5, y: 1), .cubic(c1x: -0.3, c1y: 0.45, c2x: 0.15, c2y: -0.2, x: 0.5, y: 0.25),
        .cubic(c1x: 0.85, c1y: -0.2, c2x: 1.3, c2y: 0.45, x: 0.5, y: 1), .close,
    ]
}
