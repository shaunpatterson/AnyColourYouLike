import Foundation

extension ShapeLibrary {
    static let basicShapes: [ShapeDrawing] = [
        .init("Square", "M 0 0 L 100 0 100 100 0 100"),
        .init("Rounded Square", "R 0 0 100 100 18"),
        .init("Circle", "E 50 50 50 50"),
        .init("Squircle", "M 50 0 C 92 0 100 8 100 50 C 100 92 92 100 50 100 C 8 100 0 92 0 50 C 0 8 8 0 50 0"),
        .init("Capsule", "R 0 22 100 56 28"),
        .init("Semicircle", "M 0 75 A 50 75 50 180 180"),
        .init("Quarter Circle", "M 0 100 A 0 100 100 270 90"),
        .init("Pie", "M 50 50 A 50 50 50 0 270"),
        .init("Ring", "E 50 50 50 50 O 50 50 30 30"),
        .init("Half Ring", "M 0 75 A 50 75 50 180 180 A 50 75 28 0 -180"),
        .init("Arch", "M 0 100 A 50 50 50 180 180 L 100 100 72 100 A 50 50 22 0 -180 L 28 100"),
        .init("Lens", "M 50 0 C 88 24 88 76 50 100 C 12 76 12 24 50 0"),
        .init("Teardrop", "M 100 0 A 50 50 50 0 270"),
        .init("Triangle", "M 50 0 L 100 100 0 100"),
        .init("Equilateral Triangle", "M 50 6.7 L 100 93.3 0 93.3"),
        .init("Right Triangle", "M 0 0 L 100 100 0 100"),
        .init("Diamond", "M 50 0 L 100 50 50 100 0 50"),
        .init("Kite", "M 50 0 L 90 35 50 100 10 35"),
        .init("Parallelogram", "M 25 0 L 100 0 75 100 0 100"),
        .init("Trapezoid", "M 22 0 L 78 0 100 100 0 100"),
        .init("Pentagon", path: regularPolygon(5, from: -90)),
        .init("Hexagon", path: regularPolygon(6, from: 0)),
        .init("Heptagon", path: regularPolygon(7, from: -90)),
        .init("Octagon", path: regularPolygon(8, from: 22.5)),
        .init("Nonagon", path: regularPolygon(9, from: -90)),
        .init("Decagon", path: regularPolygon(10, from: 0)),
        .init("Dodecagon", path: regularPolygon(12, from: 15)),
        .init("Cross", "M 33 0 L 67 0 67 33 100 33 100 67 67 67 67 100 33 100 33 67 0 67 0 33 33 33"),
        .init("Frame", "M 0 0 L 100 0 100 100 0 100 H 18 18 L 82 18 82 82 18 82"),
        .init("Rounded Frame", "R 0 0 100 100 24 W 17 17 66 66 12"),
        .init("L Shape", "M 0 0 L 38 0 38 62 100 62 100 100 0 100"),
        .init("T Shape", "M 0 0 L 100 0 100 34 67 34 67 100 33 100 33 34 0 34"),
        .init("Snipped Rectangle", "M 0 0 L 74 0 100 26 100 100 0 100"),
        .init("Folded Corner", "M 0 0 L 100 0 100 68 68 68 68 100 0 100 M 74 74 L 98 74 74 98"),
        .init(
            "Plaque",
            "M 18 0 L 82 0 Q 82 18 100 18 L 100 82 Q 82 82 82 100 L 18 100 Q 18 82 0 82 L 0 18 Q 18 18 18 0"),
        .init(
            "Cube",
            "M 50 0 L 94 22 50 44 6 22 M 3 27 L 47 49 47 99 3 77 M 97 27 L 97 77 53 99 53 49"),
    ]

    private static func regularPolygon(_ sides: Int, from start: Double) -> [PathElement] {
        var outline = ShapeOutline()
        outline.polygon(
            (0..<sides).map {
                ShapeOutline.polar(Point(x: 50, y: 50), 50, start + Double($0) * 360 / Double(sides))
            }, hole: false)
        return outline.fitted.path
    }
}
