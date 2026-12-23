extension ShapeLibrary {
    private static let lessThan = ShapeOutline(script: "M 92 8 L 92 28 32 50 92 72 92 92 8 58 8 42").path
    private static let lessOrEqual = ShapeOutline(
        script: "M 90 2 L 90 20 38 36 90 52 90 70 10 44 10 28 M 10 82 L 90 82 90 98 10 98"
    ).path
    private static let leftBrace = ShapeOutline(
        script: """
            M 70 0 C 46 0 40 8 40 22 L 40 38 C 40 44 35 46 26 46 L 26 54 C 35 54 40 56 40 62 L 40 78
            C 40 92 46 100 70 100 L 70 90 C 59 90 56 86 56 78 L 56 62 C 56 56 52 52 46 50 C 52 48 56 44 56 38
            L 56 22 C 56 14 59 10 70 10
            """
    ).path

    static let mathShapes: [ShapeDrawing] = operators + notation

    private static let operators: [ShapeDrawing] = [
        .init("Plus", "M 40 5 L 60 5 60 40 95 40 95 60 60 60 60 95 40 95 40 60 5 60 5 40 40 40"),
        .init("Minus", "M 5 40 L 95 40 95 60 5 60"),
        .init("Multiply", "M 22 8 L 50 36 78 8 92 22 64 50 92 78 78 92 50 64 22 92 8 78 36 50 8 22"),
        .init("Divide", "M 5 42 L 95 42 95 58 5 58 E 50 19 11 11 E 50 81 11 11"),
        .init("Equals", "M 5 22 L 95 22 95 40 5 40 M 5 60 L 95 60 95 78 5 78"),
        .init(
            "Not Equal",
            """
            M 64 4 L 79 4 71 22 95 22 95 40 63 40 53 60 95 60 95 78 45 78 37 96 22 96 30 78 5 78 5 60 38 60
            48 40 5 40 5 22 56 22
            """),
        .init("Less Than", path: lessThan),
        .init("Greater Than", path: ShapeOutline.mirrored(lessThan)),
        .init("Less Than or Equal", path: lessOrEqual),
        .init("Greater Than or Equal", path: ShapeOutline.mirrored(lessOrEqual)),
        .init(
            "Plus Minus",
            """
            M 42 4 L 58 4 58 29 90 29 90 45 58 45 58 70 42 70 42 45 10 45 10 29 42 29
            M 10 80 L 90 80 90 96 10 96
            """),
        .init(
            "Approximately Equal",
            """
            M 5 32 C 20 12 36 14 52 26 C 66 36 78 34 95 18 L 95 36 C 78 54 62 54 46 42 C 32 32 20 34 5 50
            M 5 66 C 20 46 36 48 52 60 C 66 70 78 68 95 52 L 95 70 C 78 88 62 88 46 76 C 32 66 20 68 5 84
            """),
        .init(
            "Percent",
            "E 24 24 20 20 O 24 24 8 8 E 76 76 20 20 O 76 76 8 8 M 78 4 L 94 4 22 96 6 96"),
    ]

    private static let notation: [ShapeDrawing] = [
        .init(
            "Infinity",
            """
            M 50 38 C 60 27 66 22 76 22 C 90 22 100 34 100 50 C 100 66 90 78 76 78 C 66 78 60 73 50 62
            C 40 73 34 78 24 78 C 10 78 0 66 0 50 C 0 34 10 22 24 22 C 34 22 40 27 50 38
            H 59 50 C 67 40 70 36 76 36 C 82 36 86 42 86 50 C 86 58 82 64 76 64 C 70 64 67 60 59 50
            H 41 50 C 33 40 30 36 24 36 C 18 36 14 42 14 50 C 14 58 18 64 24 64 C 30 64 33 60 41 50
            """),
        .init("Square Root", "M 0 56 L 18 48 32 72 52 5 100 5 100 19 63 19 40 95 30 95 10 61 4 64"),
        .init(
            "Pi",
            """
            M 3 30 C 10 14 18 10 30 10 L 97 10 97 27 79 27 79 76 C 79 85 88 85 91 77 L 98 82
            C 93 100 62 100 62 78 L 62 27 43 27 C 43 60 38 80 27 96 L 11 88 C 23 70 27 50 27 27
            C 19 27 14 30 11 36
            """),
        .init(
            "Sigma",
            "M 10 2 L 90 2 90 26 76 26 76 18 38 18 66 50 38 82 76 82 76 74 90 74 90 98 10 98 10 88 44 50 10 12"),
        .init(
            "Integral",
            """
            M 82 10 C 80 16 72 16 70 12 C 62 8 58 16 58 32 L 56 70 C 54 92 44 100 30 99 C 20 98 14 92 18 86
            C 22 81 29 83 30 88 C 39 92 42 84 42 68 L 44 30 C 46 8 56 0 70 1 C 80 2 84 6 82 10
            """),
        .init("Angle", "M 80 4 L 94 14 32 81 98 81 98 96 2 96"),
        .init("Delta", "M 50 4 L 98 94 2 94 H 50 36 L 76 82 24 82"),
        .init(
            "Factorial",
            "M 37 2 L 63 2 58 66 42 66 M 39 76 L 61 76 61 98 39 98"),
        .init("Left Brace", path: leftBrace),
        .init("Right Brace", path: ShapeOutline.mirrored(leftBrace)),
        .init(
            "Brackets",
            "M 8 0 L 34 0 34 12 22 12 22 88 34 88 34 100 8 100 M 92 0 L 66 0 66 12 78 12 78 88 66 88 66 100 92 100"),
    ]
}
