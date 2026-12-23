import Foundation

extension ShapeLibrary {
    private static let thumbsUp = ShapeOutline(
        script: """
            M 0 45 L 18 45 18 95 0 95
            M 24 46 C 36 40 44 28 46 14 C 47 4 49 2 54 2 C 62 2 67 10 64 22 L 60 38 88 38 C 96 38 101 44 99 50
            C 98 54 96 55 93 56 C 98 59 98 68 91 70 C 95 74 93 82 86 83 C 89 88 85 95 77 95 L 48 95
            C 38 95 32 90 24 88
            """
    ).path

    static let symbolShapes: [ShapeDrawing] = markShapes + faceShapes

    private static let markShapes: [ShapeDrawing] = [
        .init(
            "Heart",
            """
            M 50 97 C 20 74 0 54 0 30 C 0 13 13 3 27 3 C 38 3 46 10 50 19 C 54 10 62 3 73 3
            C 87 3 100 13 100 30 C 100 54 80 74 50 97
            """),
        .init(
            "Broken Heart",
            """
            M 44 96 C 18 75 0 54 0 30 C 0 13 13 3 27 3 C 37 3 44 8 48 17 L 37 38 51 54 38 72
            M 56 96 C 82 75 100 54 100 30 C 100 13 87 3 73 3 C 65 3 59 7 54 14 L 45 38 60 54 47 72
            """),
        .init("Check Mark", "M 0 55 L 14 41 36 62 86 11 100 25 36 90"),
        .init("Cross Mark", "M 14 0 L 50 36 86 0 100 14 64 50 100 86 86 100 50 64 14 100 0 86 36 50 0 14"),
        .init("Check Circle", "E 50 50 50 50 H 21 52 L 31 42 43 54 69 28 79 38 43 74"),
        .init(
            "Cross Circle",
            "E 50 50 50 50 H 34 24 L 50 40 66 24 76 34 60 50 76 66 66 76 50 60 34 76 24 66 40 50 24 34"),
        .init("Exclamation Mark", "M 38 0 L 62 0 56 68 44 68 E 50 87 12 12"),
        .init(
            "Question Mark",
            """
            M 21 28 C 21 10 34 0 51 0 C 69 0 82 11 82 27 C 82 40 74 46 68 51 C 61 57 60 60 60 70 L 42 70
            C 42 56 46 50 55 43 C 61 38 64 35 64 28 C 64 20 59 15 51 15 C 43 15 39 20 39 28
            E 51 88 11 11
            """),
        .init("Information", "E 50 50 50 50 O 50 26 8 8 H 42 41 L 58 41 58 79 42 79"),
        .init(
            "Warning",
            """
            M 43 9 Q 50 -0.5 57 9 L 98 84 Q 101 95 89 96 L 11 96 Q -1 95 2 84
            H 44 35 L 56 35 54 66 46 66 O 50 80 7 7
            """),
        .init("Prohibited", "E 50 50 50 50 H 29.3 19.3 A 50 50 37 236 158 H 70.7 80.7 A 50 50 37 56 158"),
        .init("No Entry", "E 50 50 50 50 H 18 41 L 82 41 82 59 18 59"),
        .init("Lightning Bolt", "M 57 0 L 14 57 43 57 30 100 86 39 56 39 75 0"),
        .init(
            "Power",
            "A 50 54 46 -60 300 A 50 54 32 240 -300 M 43 0 L 57 0 57 52 43 52"),
        .init(
            "Wi-Fi",
            """
            A 50 86 70 225 90 A 50 86 55 315 -90
            Z A 50 86 42 225 90 A 50 86 27 315 -90
            Z M 50 88 A 50 88 16 225 90
            """),
        .init("Asterisk", path: asterisk()),
        .init("Recycle", path: arcArrows([150, 270, 30], sweep: 72)),
        .init(
            "Target",
            "E 50 50 50 50 O 50 50 38 38 E 50 50 26 26 O 50 50 14 14"),
        .init(
            "Crosshair",
            """
            E 50 50 38 38 O 50 50 30 30 E 50 50 7 7
            M 46 0 L 54 0 54 26 46 26 M 46 74 L 54 74 54 100 46 100
            M 0 46 L 26 46 26 54 0 54 M 74 46 L 100 46 100 54 74 54
            """),
        .init(
            "Globe",
            """
            E 50 50 50 50 O 50 50 43 43 E 50 50 25 46 O 50 50 18 40
            M 8 47 L 92 47 92 53 8 53
            """),
        .init(
            "Eye",
            """
            M 0 50 C 20 22 35 16 50 16 C 65 16 80 22 100 50 C 80 78 65 84 50 84 C 35 84 20 78 0 50
            O 50 50 23 23 E 50 50 11 11
            """),
        .init(
            "Peace",
            """
            E 50 50 50 50 O 50 50 40 40
            M 45 9 L 55 9 55 45 83 73 75 81 55 61 55 91 45 91 45 61 25 81 17 73 45 45
            """),
        .init(
            "Yin Yang",
            """
            E 50 50 50 50 O 50 50 45 45
            M 50 5 A 50 50 45 270 180 A 50 72.5 22.5 90 180 A 50 27.5 22.5 90 -180
            E 50 27.5 7 7 O 50 72.5 7 7
            """),
    ]

    private static let faceShapes: [ShapeDrawing] = [
        .init(
            "Smiley",
            """
            E 50 50 50 50 O 33 37 7 9 O 67 37 7 9
            H 23 60 Q 50 70 77 60 Q 72 83 50 83 Q 28 83 23 60
            """),
        .init(
            "Sad Face",
            """
            E 50 50 50 50 O 33 37 7 9 O 67 37 7 9
            H 27 77 Q 30 60 50 60 Q 70 60 73 77 Q 62 69 50 69 Q 38 69 27 77
            """),
        .init(
            "Neutral Face",
            "E 50 50 50 50 O 33 37 7 9 O 67 37 7 9 W 28 66 44 9 4"),
        .init(
            "Surprised Face",
            "E 50 50 50 50 O 33 37 7 9 O 67 37 7 9 O 50 70 11 13"),
        .init("Thumbs Up", path: thumbsUp),
        .init("Thumbs Down", path: ShapeOutline.flipped(thumbsUp)),
        .init("Person", "E 50 22 20 22 M 10 100 C 10 66 26 50 50 50 C 74 50 90 66 90 100"),
        .init(
            "People",
            """
            E 32 30 15 16 M 3 92 C 3 66 16 52 32 52 C 48 52 61 66 61 92
            E 71 20 13 14 M 58 41 C 62 39 66 38 71 38 C 88 38 98 52 98 76 L 68 76 C 68 62 65 49 58 41
            """),
        .init(
            "Man",
            """
            E 50 11 11 11
            M 32 26 L 68 26 Q 76 26 76 34 L 76 62 66 62 66 39 64 39 64 100 52 100 52 66 48 66 48 100 36 100
            36 39 34 39 34 62 24 62 24 34 Q 24 26 32 26
            """),
        .init(
            "Woman",
            """
            E 50 11 11 11
            M 38 26 L 62 26 Q 68 26 70 32 L 82 61 72 65 64 43 63 43 76 73 62 73 62 100 52 100 52 73 48 73
            48 100 38 100 38 73 24 73 37 43 36 43 28 65 18 61 30 32 Q 32 26 38 26
            """),
    ]

    /// Six rounded arms round the middle.
    private static func asterisk() -> [PathElement] {
        var outline = ShapeOutline()
        let center = Point(x: 50, y: 50)
        var points: [Point] = []
        for arm in 0..<6 {
            let angle = Double(arm) * 60 - 90
            let tip = ShapeOutline.polar(center, 48, angle)
            points.append(ShapeOutline.polar(center, 16, angle - 30))
            points.append(ShapeOutline.polar(tip, 8, angle - 90))
            points.append(ShapeOutline.polar(tip, 8, angle + 90))
        }
        outline.polygon(points, hole: false)
        return outline.fitted.path
    }
}
