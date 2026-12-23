import Foundation

extension ShapeLibrary {
    static let starShapes: [ShapeDrawing] =
        [
            (4, 0.36), (5, 0.42), (6, 0.56), (7, 0.55), (8, 0.62), (10, 0.68), (12, 0.74), (16, 0.76), (24, 0.83),
        ].map { points, inner in
            ShapeDrawing("\(points) Point Star", path: star(points, inner: inner))
        } + [
            .init("Fat Star", path: star(5, inner: 0.62)),
            .init("Outline Star", path: outlineStar()),
            .init("Rounded Star", path: roundedStar()),
            .init("Sparkle", "M 50 0 Q 56 44 100 50 Q 56 56 50 100 Q 44 56 0 50 Q 44 44 50 0"),
            .init(
                "Sparkles",
                """
                M 36 14 Q 41 50 72 56 Q 41 62 36 98 Q 31 62 0 56 Q 31 50 36 14
                M 76 0 Q 79 18 96 21 Q 79 24 76 42 Q 73 24 56 21 Q 73 18 76 0
                M 84 58 Q 86 71 98 73 Q 86 75 84 88 Q 82 75 70 73 Q 82 71 84 58
                """),
            .init(
                "Burst",
                path: burst([50, 30, 44, 28, 50, 32, 46, 27, 48, 31, 50, 29, 42, 30, 50, 28])),
            .init(
                "Explosion",
                path: burst([50, 24, 36, 20, 48, 26, 50, 22, 34, 24, 46, 18, 50, 27, 40, 22, 49, 25, 38, 21])),
            .init("Seal", path: scalloped(16)),
            .init("Scalloped Circle", path: scalloped(9)),
        ]

    /// A star with `points` tips, its valleys at `inner` of the tip radius.
    static func starPoints(_ points: Int, center: Point, radius: Double, inner: Double) -> [Point] {
        (0..<points * 2).map { index in
            ShapeOutline.polar(
                center, index.isMultiple(of: 2) ? radius : radius * inner, -90 + Double(index) * 180 / Double(points))
        }
    }

    private static func star(_ points: Int, inner: Double) -> [PathElement] {
        var outline = ShapeOutline()
        outline.polygon(starPoints(points, center: Point(x: 50, y: 50), radius: 50, inner: inner), hole: false)
        return outline.fitted.path
    }

    private static func outlineStar() -> [PathElement] {
        var outline = ShapeOutline()
        let center = Point(x: 50, y: 52)
        outline.polygon(starPoints(5, center: center, radius: 52, inner: 0.45), hole: false)
        outline.polygon(starPoints(5, center: center, radius: 30, inner: 0.45), hole: true)
        return outline.fitted.path
    }

    private static func roundedStar() -> [PathElement] {
        var outline = ShapeOutline()
        let corners = starPoints(5, center: Point(x: 50, y: 50), radius: 50, inner: 0.52)
        func between(_ a: Point, _ b: Point, _ t: Double) -> Point {
            Point(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t)
        }
        for (index, corner) in corners.enumerated() {
            let previous = corners[(index + corners.count - 1) % corners.count]
            let next = corners[(index + 1) % corners.count]
            let entry = between(corner, previous, 0.28)
            if index == 0 { outline.move(to: entry, hole: false) } else { outline.line(to: entry) }
            outline.add([corner, between(corner, next, 0.28)])
        }
        return outline.fitted.path
    }

    private static func burst(_ radii: [Double]) -> [PathElement] {
        var outline = ShapeOutline()
        outline.polygon(
            radii.enumerated().map { index, radius in
                ShapeOutline.polar(Point(x: 50, y: 50), radius, -90 + Double(index) * 360 / Double(radii.count))
            }, hole: false)
        return outline.fitted.path
    }

    private static func scalloped(_ bumps: Int) -> [PathElement] {
        var outline = ShapeOutline()
        let center = Point(x: 50, y: 50)
        let step = 360 / Double(bumps)
        outline.move(to: ShapeOutline.polar(center, 43, 0), hole: false)
        for index in 0..<bumps {
            let angle = Double(index) * step
            outline.add([
                ShapeOutline.polar(center, 55, angle + step / 2), ShapeOutline.polar(center, 43, angle + step),
            ])
        }
        return outline.fitted.path
    }
}
