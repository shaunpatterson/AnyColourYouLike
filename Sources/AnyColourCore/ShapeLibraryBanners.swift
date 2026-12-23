extension ShapeLibrary {
    static let bannerShapes: [ShapeDrawing] = [
        .init(
            "Ribbon Banner",
            """
            M 17 22 L 83 22 83 66 17 66
            M 0 36 L 13 36 13 70 32 70 32 80 0 80 9 58
            M 100 36 L 87 36 87 70 68 70 68 80 100 80 91 58
            """),
        .init(
            "Wave Banner",
            "M 0 26 C 30 2 62 50 100 24 L 100 74 C 70 98 38 50 0 76"),
        .init(
            "Double Wave",
            """
            M 0 24 C 30 4 62 44 100 22 L 100 42 C 70 64 38 24 0 44
            M 0 58 C 30 38 62 78 100 56 L 100 76 C 70 98 38 58 0 78
            """),
        .init(
            "Arched Banner",
            "M 0 42 C 28 12 72 12 100 42 L 86 76 C 66 54 34 54 14 76"),
        .init("Swallowtail Banner", "M 0 22 L 100 22 82 50 100 78 0 78 18 50"),
        .init("Hanging Banner", "M 14 0 L 86 0 86 100 50 82 14 100"),
        .init("Bookmark", "M 22 0 L 78 0 78 100 50 74 22 100"),
        .init("Pennant", "M 4 0 L 12 0 12 100 4 100 M 16 4 L 100 28 16 52"),
        .init(
            "Vertical Scroll",
            """
            M 16 4 L 88 4 C 101 4 101 26 88 26 L 80 26 80 82 C 80 92 74 96 66 96 L 14 96 C 0 96 0 76 14 76
            L 22 76 22 14 C 22 8 20 4 16 4
            """),
        .init(
            "Horizontal Scroll",
            """
            M 4 84 L 4 12 C 4 -0.5 26 -0.5 26 12 L 26 20 82 20 C 92 20 96 26 96 34 L 96 86 C 96 100 76 100 76 86
            L 76 78 14 78 C 8 78 4 80 4 84
            """),
        .init("Shield", "M 50 0 L 94 14 C 94 58 80 84 50 100 C 20 84 6 58 6 14"),
        .init("Crest", "M 6 0 L 94 0 94 50 C 94 76 76 90 50 100 C 24 90 6 76 6 50"),
        .init(
            "Award Ribbon",
            """
            E 50 34 32 32 O 50 34 20 20 E 50 34 11 11
            M 30 62 L 46 70 34 100 28 87 15 90 M 70 62 L 54 70 66 100 72 87 85 90
            """),
    ]
}
