import Foundation

extension ShapeLibrary {
    static let placeShapes: [ShapeDrawing] = buildingShapes + landmarkShapes

    private static let buildingShapes: [ShapeDrawing] = [
        .init("House", "M 50 2 L 100 45 87 45 87 98 60 98 60 66 40 66 40 98 13 98 13 45 0 45"),
        .init(
            "Cottage",
            """
            M 50 6 L 66 19 66 8 80 8 80 31 100 48 89 48 89 97 11 97 11 48 0 48
            H 22 56 L 40 56 40 73 22 73 H 60 56 L 78 56 78 73 60 73
            """),
        .init(
            "Office Building",
            path: windowed("M 16 0 L 84 0 84 100 58 100 58 84 42 84 42 100 16 100", columns: [26, 45, 64], rows: 4)),
        .init(
            "Skyscraper",
            """
            M 47 0 L 53 0 53 10 63 10 63 22 73 22 73 100 27 100 27 22 37 22 37 10 47 10
            H 36 30 L 43 30 43 90 36 90 H 46.5 30 L 53.5 30 53.5 90 46.5 90 H 57 30 L 64 30 64 90 57 90
            """),
        .init(
            "City Skyline",
            """
            M 0 100 L 0 55 14 55 14 34 30 34 30 66 38 66 38 8 54 8 54 46 61 46 61 28 70 16 79 28 79 60
            86 60 86 40 100 40 100 100
            """),
        .init(
            "Factory",
            """
            M 0 100 L 2 8 16 8 19 56 42 40 42 56 67 40 67 56 100 36 100 100
            H 14 70 L 28 70 28 84 14 84 H 43 70 L 57 70 57 84 43 84 H 72 70 L 86 70 86 84 72 84
            """),
        .init(
            "Church",
            """
            M 46 0 L 54 0 54 8 62 8 62 15 54 15 54 23 72 40 72 56 100 72 100 100 59 100 59 83
            C 59 71 41 71 41 83 L 41 100 0 100 0 72 28 56 28 40 46 23 46 15 38 15 38 8 46 8
            O 50 45 8 8
            """),
        .init(
            "School",
            """
            M 50 2 L 74 22 74 42 100 42 100 98 59 98 59 76 41 76 41 98 0 98 0 42 26 42 26 22
            O 50 31 9 9
            H 8 54 L 20 54 20 68 8 68 H 27 54 L 39 54 39 68 27 68 H 61 54 L 73 54 73 68 61 68
            H 80 54 L 92 54 92 68 80 68
            """),
        .init(
            "Hospital",
            """
            M 8 12 L 92 12 92 100 8 100
            H 43 24 L 57 24 57 37 70 37 70 51 57 51 57 64 43 64 43 51 30 51 30 37 43 37
            H 39 76 L 61 76 61 96 39 96
            """),
        .init(
            "Shop",
            """
            M 10 4 L 90 4 100 30 Q 90 44 80 30 Q 70 44 60 30 Q 50 44 40 30 Q 30 44 20 30 Q 10 44 0 30
            M 8 44 L 92 44 92 100 8 100 H 17 56 L 52 56 52 82 17 82 H 62 56 L 83 56 83 96 62 96
            """),
        .init(
            "Bank",
            """
            M 50 0 L 100 23 100 30 0 30 0 23 O 50 18 6 6
            M 9 35 L 21 35 21 80 9 80 M 32 35 L 44 35 44 80 32 80 M 56 35 L 68 35 68 80 56 80
            M 79 35 L 91 35 91 80 79 80
            M 4 84 L 96 84 96 90 4 90 M 0 93 L 100 93 100 100 0 100
            """),
        .init(
            "Barn",
            """
            M 50 4 L 82 17 97 44 90 44 90 100 10 100 10 44 3 44 18 17
            O 50 30 8 8 H 32 58 L 68 58 68 100 63 100 63 68 53 79 63 90 63 100 37 100 37 90 47 79 37 68
            37 100 32 100
            """),
    ]

    private static let landmarkShapes: [ShapeDrawing] = [
        .init(
            "Castle",
            """
            M 0 100 L 0 16 7 16 7 26 13 26 13 16 20 16 20 26 27 26 27 46 34 46 34 37 42 37 42 46 58 46 58 37
            66 37 66 46 73 46 73 26 80 26 80 16 87 16 87 26 93 26 93 16 100 16 100 100 62 100 62 78
            C 62 62 38 62 38 78 L 38 100
            H 9 40 L 18 40 18 55 9 55 H 82 40 L 91 40 91 55 82 55
            """),
        .init(
            "Tent",
            "M 48 0 L 70 5 52 11 52 14 100 94 68 94 50 50 32 94 0 94 48 14"),
        .init("Pyramid", "M 48 10 L 48 92 0 74 M 52 10 L 100 70 52 92"),
        .init(
            "Lighthouse",
            """
            M 37 16 L 50 2 63 16 M 40 19 L 60 19 60 31 40 31 M 33 34 L 67 34 67 40 33 40
            M 39 43 L 61 43 70 94 30 94
            H 37.5 55 L 62.5 55 64 64 36 64 H 34.5 74 L 65.5 74 67 83 33 83
            M 35 22 L 4 13 4 34 35 28 M 65 22 L 96 13 96 34 65 28
            R 20 95 60 5 2
            """),
        .init("Windmill", path: windmill()),
        .init(
            "Bridge",
            """
            M 0 20 L 100 20 100 27 0 27
            M 0 33 L 100 33 100 84 89 84 C 89 40 55 40 55 84 L 45 84 C 45 40 11 40 11 84 L 0 84
            """),
        .init(
            "Igloo",
            """
            M 2 90 C 2 48 24 24 50 24 C 76 24 98 48 98 90 L 70 90 C 70 52 30 52 30 90
            M 36 90 C 36 62 64 62 64 90
            """),
        .init(
            "Map Pin",
            """
            M 50 100 C 42 81 15 60 15 35 C 15 16 31 0 50 0 C 69 0 85 16 85 35 C 85 60 58 81 50 100
            O 50 35 15 15
            """),
        .init(
            "Folded Map",
            "M 0 14 L 30 3 30 86 0 97 M 35 3 L 65 14 65 97 35 86 M 70 14 L 100 3 100 86 70 97"),
        .init(
            "Flag",
            "M 6 0 L 14 0 14 100 6 100 M 18 8 C 45 -0.5 66 24 100 10 L 100 52 C 68 66 45 42 18 52"),
        .init(
            "Signpost",
            """
            M 45 0 L 55 0 55 10 45 10 M 14 13 L 78 13 92 25 78 37 14 37 M 86 42 L 22 42 8 54 22 66 86 66
            M 45 70 L 55 70 55 100 45 100
            """),
        .init(
            "Island",
            """
            M 4 82 C 20 62 36 60 45 62 C 49 48 49 36 44 26 L 53 24 C 58 36 58 50 55 63 C 70 62 86 70 96 82
            M 48 23 C 38 12 24 14 16 30 C 30 23 38 24 48 23 M 48 23 C 58 10 76 12 84 30 C 70 22 60 24 48 23
            M 48 22 C 46 8 34 2 22 4 C 36 8 40 14 48 22 M 48 22 C 54 8 66 2 78 5 C 64 8 57 14 48 22
            M 0 89 Q 12.5 83 25 89 Q 37.5 95 50 89 Q 62.5 83 75 89 Q 87.5 95 100 89 L 100 95
            Q 87.5 101 75 95 Q 62.5 89 50 95 Q 37.5 101 25 95 Q 12.5 89 0 95
            """),
    ]

    /// `script` with a grid of square window holes.
    private static func windowed(_ script: String, columns: [Double], rows: Int) -> [PathElement] {
        var outline = ShapeOutline(script: script)
        for row in 0..<rows {
            let y = 9 + Double(row) * 18
            for x in columns {
                outline.polygon(
                    [Point(x: x, y: y), Point(x: x + 10, y: y), Point(x: x + 10, y: y + 10), Point(x: x, y: y + 10)],
                    hole: true)
            }
        }
        return outline.path
    }

    private static func windmill() -> [PathElement] {
        var outline = ShapeOutline(script: "M 39 52 L 61 52 72 100 28 100 H 44 82 L 56 82 56 100 44 100")
        let hub = Point(x: 50, y: 44)
        for blade in 0..<4 {
            let angle = Double(blade) * 90 - 45
            outline.polygon(
                [(6.0, 0.0), (48, 0), (48, 13), (14, 13)].map { along, across in
                    ShapeOutline.polar(ShapeOutline.polar(hub, along, angle), across, angle + 90)
                }, hole: false)
        }
        outline.ellipse(hub, Point(x: 6, y: 6), hole: false)
        return outline.path
    }
}
