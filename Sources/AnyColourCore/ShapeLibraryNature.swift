import Foundation

extension ShapeLibrary {
    /// A cloud whose flat base sits at y = 62, leaving room for weather underneath.
    private static let weatherCloud = """
        M 24 62 C 10 62 0 55 0 44 C 0 36 7 29 17 28 C 16 17 27 9 39 12 C 44 3 53 0 62 1 C 75 2 82 10 82 20
        C 93 21 100 30 100 41 C 100 53 90 62 76 62
        """

    static let natureShapes: [ShapeDrawing] = skyShapes + plantShapes

    private static let skyShapes: [ShapeDrawing] = [
        .init("Sun", path: sun()),
        .init(
            "Crescent Moon",
            """
            M 62 2 C 38 10 25 28 25 48 C 25 72 45 89 68 89 C 79 89 89 86 97 79 C 87 93 71 100 52 100
            C 23 100 2 78 2 51 C 2 22 28 0 62 2
            """),
        .init(
            "Cloud",
            """
            M 24 84 C 10 84 0 75 0 63 C 0 53 7 45 17 43 C 16 29 27 19 39 22 C 44 11 53 7 62 9
            C 75 11 82 21 82 34 C 93 35 100 46 100 59 C 100 73 90 84 76 84
            """),
        .init(
            "Rain Cloud",
            """
            \(weatherCloud)
            M 26 69 L 33 69 22 92 15 92 M 50 72 L 57 72 46 99 39 99 M 74 69 L 81 69 70 92 63 92
            """),
        .init("Storm Cloud", weatherCloud + " M 48 66 L 68 66 55 78 66 78 36 100 45 83 34 83"),
        .init("Snow Cloud", weatherCloud + " E 24 76 6 6 E 50 72 6 6 E 76 76 6 6 E 37 92 6 6 E 63 92 6 6"),
        .init("Snowflake", path: snowflake()),
        .init(
            "Raindrop",
            "M 50 0 C 62 22 85 43 85 65 C 85 85 69 100 50 100 C 31 100 15 85 15 65 C 15 43 38 22 50 0"),
        .init(
            "Flame",
            """
            M 52 0 C 55 18 70 28 78 42 C 89 59 86 80 72 91 C 66 97 58 100 50 100 C 28 100 14 86 14 66
            C 14 52 22 42 30 34 C 30 44 34 50 40 52 C 36 34 40 14 52 0
            H 51 57 C 56 67 66 72 66 81 C 66 89 59 94 50 94 C 41 94 35 89 35 81 C 35 72 47 69 51 57
            """),
        .init("Mountain", "M 0 92 L 35 18 53 52 67 34 100 92 H 35 29 L 44 48 39 45 35 50 30 44 25 49"),
        .init(
            "Waves",
            """
            M 0 22 Q 12.5 8 25 22 Q 37.5 36 50 22 Q 62.5 8 75 22 Q 87.5 36 100 22 L 100 34
            Q 87.5 48 75 34 Q 62.5 20 50 34 Q 37.5 48 25 34 Q 12.5 20 0 34
            M 0 62 Q 12.5 48 25 62 Q 37.5 76 50 62 Q 62.5 48 75 62 Q 87.5 76 100 62 L 100 74
            Q 87.5 88 75 74 Q 62.5 60 50 74 Q 37.5 88 25 74 Q 12.5 60 0 74
            """),
    ]

    private static let plantShapes: [ShapeDrawing] = [
        .init(
            "Leaf",
            """
            M 96 4 C 97 60 70 93 30 87 L 10 100 4 94 17 78 C 8 37 42 5 96 4
            H 28 71 C 42 52 58 37 77 24 C 61 43 47 58 34 75
            """),
        .init(
            "Tree",
            """
            M 43 71 C 30 77 12 69 14 55 C 1 49 1 30 18 26 C 16 10 36 1 48 9 C 58 -0.5 82 4 82 22
            C 99 26 101 48 86 55 C 90 69 72 78 57 71 L 58 100 42 100
            """),
        .init(
            "Pine Tree",
            "M 50 0 L 76 30 64 30 84 56 70 56 94 82 56 82 56 100 44 100 44 82 6 82 30 56 16 56 36 30 24 30"),
        .init(
            "Palm Tree",
            """
            M 46 30 C 56 50 56 72 50 100 L 64 100 C 68 70 64 48 54 29
            M 50 27 C 38 14 18 14 4 34 C 24 26 36 28 50 27 M 50 27 C 62 12 84 12 98 34 C 78 24 64 28 50 27
            M 50 25 C 46 8 30 0 14 4 C 32 8 40 16 50 25 M 50 25 C 56 8 72 0 88 6 C 70 9 60 16 50 25
            """),
        .init("Flower", path: flower(petals: 6, width: 46)),
        .init("Daisy", path: flower(petals: 12, width: 20)),
        .init(
            "Tulip",
            """
            M 22 4 L 36 19 50 2 64 19 78 4 78 34 C 78 51 66 61 50 61 C 34 61 22 51 22 34
            M 47 66 L 53 66 53 100 47 100
            M 45 94 C 28 94 16 83 14 67 C 31 68 43 77 45 94 M 55 94 C 72 94 84 83 86 67 C 69 68 57 77 55 94
            """),
        .init(
            "Four Leaf Clover",
            path: clover()),
        .init(
            "Cactus",
            """
            M 40 100 L 40 70 26 70 C 16 70 10 65 10 56 L 10 35 C 10 26 24 26 24 35 L 24 54 40 54 40 13
            C 40 -0.5 60 -0.5 60 13 L 60 44 76 44 76 25 C 76 16 90 16 90 25 L 90 46 C 90 55 84 60 74 60
            L 60 60 60 100
            """),
        .init(
            "Mushroom",
            """
            M 50 4 C 80 4 100 28 100 50 C 100 57 94 59 86 59 L 14 59 C 6 59 0 57 0 50 C 0 28 20 4 50 4
            O 30 30 9 9 O 62 22 7 7 O 76 43 8 8
            M 36 64 L 64 64 70 91 Q 71 100 61 100 L 39 100 Q 29 100 30 91
            """),
        .init(
            "Apple",
            """
            M 50 27 C 58 19 72 16 82 21 C 95 29 99 42 98 56 C 95 80 78 100 66 100 C 59 100 57 96 50 96
            C 43 96 41 100 34 100 C 22 100 5 80 2 56 C 1 42 5 29 18 21 C 28 16 42 19 50 27
            M 50 19 C 49 7 58 0 72 0 C 72 12 64 19 50 19
            """),
        .init(
            "Cherries",
            """
            E 24 76 22 22 E 75 79 21 21
            M 20 54 Q 36 22 74 2 L 80 8 Q 84 34 80 58 L 73 58 Q 76 36 73 13 Q 44 31 27 57
            """),
        .init(
            "Acorn",
            """
            M 11 45 C 11 25 28 14 45 14 L 47 1 57 1 54 14 C 72 14 89 25 89 45
            M 17 51 L 83 51 C 83 77 66 93 50 100 C 34 93 17 77 17 51
            """),
    ]

    private static func sun() -> [PathElement] {
        var outline = ShapeOutline()
        let center = Point(x: 50, y: 50)
        outline.ellipse(center, Point(x: 23, y: 23), hole: false)
        for ray in 0..<8 {
            let angle = Double(ray) * 45
            outline.polygon(
                [
                    ShapeOutline.polar(center, 29, angle - 14), ShapeOutline.polar(center, 50, angle),
                    ShapeOutline.polar(center, 29, angle + 14),
                ], hole: false)
        }
        return outline.path
    }

    /// Six barbed arms drawn as one outline.
    private static func snowflake() -> [PathElement] {
        var outline = ShapeOutline()
        let arm: [(along: Double, across: Double)] = [
            (23, -3), (33, -14), (38, -10), (31, -3), (49, -3), (49, 3), (31, 3), (38, 10), (33, 14), (23, 3),
        ]
        var points: [Point] = []
        for index in 0..<6 {
            let angle = Double(index) * 60 - 90
            points.append(ShapeOutline.polar(Point(x: 50, y: 50), 6, angle - 30))
            points += arm.map { step in
                ShapeOutline.polar(ShapeOutline.polar(Point(x: 50, y: 50), step.along, angle), step.across, angle + 90)
            }
        }
        outline.polygon(points, hole: false)
        return outline.fitted.path
    }

    private static func flower(petals: Int, width: Double) -> [PathElement] {
        var outline = ShapeOutline()
        let center = Point(x: 50, y: 50)
        let step = 360 / Double(petals)
        outline.move(to: ShapeOutline.polar(center, 24, -step / 2), hole: false)
        for petal in 0..<petals {
            let angle = Double(petal) * step
            let tip = ShapeOutline.polar(center, 48, angle)
            let next = ShapeOutline.polar(center, 24, angle + step / 2)
            outline.add([
                ShapeOutline.polar(center, 36, angle - step / 2), ShapeOutline.polar(tip, width / 2, angle - 90), tip,
            ])
            outline.add([
                ShapeOutline.polar(tip, width / 2, angle + 90), ShapeOutline.polar(center, 36, angle + step / 2), next,
            ])
        }
        outline.ellipse(center, Point(x: 14, y: 14), hole: true)
        return outline.fitted.path
    }

    /// Four heart-shaped leaves and a stalk.
    private static func clover() -> [PathElement] {
        var outline = ShapeOutline()
        let center = Point(x: 46, y: 46)
        for leaf in 0..<4 {
            let turn = Double(leaf) * 90
            func point(_ along: Double, _ across: Double) -> Point {
                ShapeOutline.polar(ShapeOutline.polar(center, along, turn - 45), across, turn + 45)
            }
            // Leaf coordinates: distance out along the leaf's axis, then sideways.
            func at(_ out: Double, _ side: Double) -> Point {
                point((out - side) * 0.7071, (out + side) * 0.7071)
            }
            outline.move(to: at(3, 0), hole: false)
            outline.add([at(14, -12), at(24, -28), at(38, -22)])
            outline.add([at(50, -16), at(46, -2), at(36, 0)])
            outline.add([at(46, 2), at(50, 16), at(38, 22)])
            outline.add([at(24, 28), at(14, 12), at(3, 0)])
        }
        outline.move(to: Point(x: 48, y: 48), hole: false)
        outline.add([Point(x: 63, y: 63), Point(x: 74, y: 86), Point(x: 96, y: 90)])
        outline.line(to: Point(x: 92, y: 98))
        outline.add([Point(x: 68, y: 93), Point(x: 59, y: 66), Point(x: 44, y: 49)])
        return outline.fitted.path
    }
}
