import Foundation

extension ShapeLibrary {
    static let toolShapes: [ShapeDrawing] = hardwareShapes + deviceShapes

    private static let hardwareShapes: [ShapeDrawing] = [
        .init(
            "Padlock",
            """
            R 14 45 72 53 8 H 45 85 L 47 73 C 39 70 39 57 50 57 C 61 57 61 70 53 73 L 55 85
            M 27 41 L 27 26 C 27 12 37 2 50 2 C 63 2 73 12 73 26 L 73 41 62 41 62 26 C 62 18 57 13 50 13
            C 43 13 38 18 38 26 L 38 41
            """),
        .init(
            "Open Padlock",
            """
            R 4 45 70 53 8 O 39 71 9 9
            M 53 41 L 53 26 C 53 12 63 2 76 2 C 89 2 99 12 99 26 L 99 36 88 36 88 26 C 88 18 83 13 76 13
            C 69 13 64 18 64 26 L 64 41
            """),
        .init(
            "Key",
            """
            M 48.7 42 L 100 42 100 58 94 58 94 73 84 73 84 58 77 58 77 69 67 69 67 58 48.7 58
            B 25 50 25 25 19 322
            O 18 50 8 8
            """),
        .init(
            "Magnifying Glass",
            "B 40 40 39 39 55 340 L 97 85 Q 100 91 95 95 Q 91 100 85 97 O 40 40 28 28"),
        .init("Gear", path: gear(teeth: 8, bore: 17)),
        .init("Cog", path: gear(teeth: 12, bore: 26)),
        .init(
            "Hammer",
            """
            M 14 8 L 62 8 C 78 10 92 20 96 36 L 82 32 C 76 27 70 27 62 27 L 62 34 44 34 44 27 14 27
            M 45 38 L 61 38 59 100 47 100
            """),
        .init(
            "Wrench",
            """
            B 50 24 24 24 240 -125 L 40 71.5 B 50 84 16 16 231 -282 L 60 45.8 B 50 24 24 24 65 -125
            L 62 22 50 31 38 22
            O 50 85 6 6
            """),
        .init(
            "Flask",
            """
            M 34 0 L 66 0 66 9 61 9 61 36 92 86 C 96 93 92 100 84 100 L 16 100 C 8 100 4 93 8 86 L 39 36
            39 9 34 9
            H 45 40 L 55 40 70 64 30 64
            """),
        .init(
            "Anchor",
            """
            E 50 13 13 13 O 50 13 6 6
            M 45 28 L 55 28 55 36 73 36 73 46 55 46 55 89 C 70 87 80 78 83 67 L 74 69 89 48 100 73 93 69
            C 88 89 70 100 50 100 C 30 100 12 89 7 69 L 0 73 11 48 26 69 17 67 C 20 78 30 87 45 89 L 45 46
            27 46 27 36 45 36
            """),
        .init(
            "Hourglass",
            """
            M 12 0 L 88 0 88 9 12 9 M 12 91 L 88 91 88 100 12 100
            M 20 13 L 80 13 C 80 32 60 40 56 50 C 60 60 80 68 80 87 L 20 87 C 20 68 40 60 44 50
            C 40 40 20 32 20 13
            """),
        .init(
            "Dumbbell",
            """
            M 0 35 L 8 35 8 20 24 20 24 43 76 43 76 20 92 20 92 35 100 35 100 65 92 65 92 80 76 80 76 57 24 57
            24 80 8 80 8 65 0 65
            """),
        .init(
            "Trophy",
            """
            M 26 2 L 74 2 74 30 C 74 46 64 56 55 58 L 55 72 68 80 68 86 32 86 32 80 45 72 45 58
            C 36 56 26 46 26 30
            M 22 9 L 5 9 C 5 30 12 42 28 45 L 26 37 C 17 35 13 27 12 16 L 22 16
            M 78 9 L 95 9 C 95 30 88 42 72 45 L 74 37 C 83 35 87 27 88 16 L 78 16
            M 22 90 L 78 90 78 100 22 100
            """),
        .init(
            "Medal",
            """
            M 18 0 L 38 0 52 30 40 36 M 82 0 L 62 0 48 30 60 36
            E 50 67 31 31
            H 50 48 L 55 61 69 61 58 70 62 84 50 76 38 84 42 70 31 61 45 61
            """),
    ]

    private static let deviceShapes: [ShapeDrawing] = [
        .init(
            "Clock",
            "E 50 50 50 50 O 50 50 40 40 M 46 18 L 54 18 54 46 74 46 74 54 46 54"),
        .init(
            "Alarm Clock",
            """
            E 50 55 40 40 O 50 55 32 32 M 46 32 L 53 32 53 52 66 52 66 59 46 59
            M 4 28 C 0 16 14 2 30 6 M 96 28 C 100 16 86 2 70 6
            M 22 86 L 31 91 24 100 15 95 M 78 86 L 69 91 76 100 85 95
            """),
        .init(
            "Stopwatch",
            """
            M 40 0 L 60 0 60 9 54 9 54 16 46 16 46 9 40 9
            E 50 58 41 41 O 50 58 32 32 M 46 34 L 54 34 54 62 46 62
            """),
        .init(
            "Camera",
            """
            M 0 25 L 27 25 35 11 65 11 73 25 100 25 100 89 0 89
            O 50 56 25 25 E 50 56 16 16 O 86 37 5 5
            """),
        .init("Video Camera", "R 0 24 68 52 8 M 72 42 L 100 24 100 76 72 58"),
        .init("Phone", "R 22 0 56 100 11 W 28 11 44 72 2 O 50 92 4 4"),
        .init("Tablet", "R 9 0 82 100 9 W 16 8 68 78 2 O 50 93 3.5 3.5"),
        .init(
            "Laptop",
            "R 12 12 76 58 6 W 19 19 62 44 2 M 0 74 L 100 74 93 86 7 86"),
        .init(
            "Monitor",
            "R 0 6 100 68 6 W 7 13 86 54 2 M 41 77 L 59 77 62 88 74 88 74 95 26 95 26 88 38 88"),
        .init(
            "Headphones",
            "M 6 64 A 50 52 44 180 180 L 94 64 83 64 A 50 52 33 0 -180 L 17 64 R 4 58 21 36 8 R 75 58 21 36 8"),
        .init(
            "Microphone",
            """
            R 33 0 34 60 17
            M 19 38 L 28 38 28 45 C 28 59 38 69 50 69 C 62 69 72 59 72 45 L 72 38 81 38 81 45
            C 81 63 69 76 54 78 L 54 90 70 90 70 100 30 100 30 90 46 90 46 78 C 31 76 19 63 19 45
            """),
        .init(
            "Battery",
            """
            M 2 25 L 89 25 89 39 98 39 98 61 89 61 89 75 2 75 W 9 32 73 36 2
            M 15 38 L 30 38 30 62 15 62 M 38 38 L 53 38 53 62 38 62 M 61 38 L 76 38 76 62 61 62
            """),
    ]

    /// A toothed wheel with a round bore.
    private static func gear(teeth: Int, bore: Double) -> [PathElement] {
        var outline = ShapeOutline()
        let center = Point(x: 50, y: 50)
        let step = 360 / Double(teeth)
        let profile = [(0.0, 38.0), (0.14, 50), (0.38, 50), (0.52, 38), (0.76, 37)]
        outline.polygon(
            (0..<teeth).flatMap { tooth in
                profile.map { turn, radius in
                    ShapeOutline.polar(center, radius, (Double(tooth) + turn) * step - 90 - step / 4)
                }
            }, hole: false)
        outline.ellipse(center, Point(x: bore, y: bore), hole: true)
        return outline.path
    }
}
