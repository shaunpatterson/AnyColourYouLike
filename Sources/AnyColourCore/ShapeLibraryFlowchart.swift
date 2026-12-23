import Foundation

extension ShapeLibrary {
    static let flowchartShapes: [ShapeDrawing] = processSymbols + storageSymbols

    private static let processSymbols: [ShapeDrawing] = [
        .init("Process", "M 0 20 L 100 20 100 80 0 80"),
        .init("Alternate Process", "R 0 20 100 60 10"),
        .init("Terminator", "R 0 30 100 40 20"),
        .init("Decision", "M 50 12 L 100 50 50 88 0 50"),
        .init("Data", "M 20 20 L 100 20 80 80 0 80"),
        .init(
            "Predefined Process",
            "M 0 20 H 10 24 L 14 24 14 76 10 76 H 86 24 L 90 24 90 76 86 76 M 0 20 L 100 20 100 80 0 80"),
        .init("Preparation", "M 0 50 L 20 20 80 20 100 50 80 80 20 80"),
        .init("Manual Input", "M 0 40 L 100 20 100 80 0 80"),
        .init("Manual Operation", "M 0 20 L 100 20 80 80 20 80"),
        .init("Delay", "M 0 20 L 60 20 C 82 20 100 33 100 50 C 100 67 82 80 60 80 L 0 80"),
        .init(
            "Display",
            "M 0 50 L 22 20 74 20 C 90 22 100 35 100 50 C 100 65 90 78 74 80 L 22 80"),
        .init("Merge", "M 0 15 L 100 15 50 90"),
        .init("Extract", "M 50 10 L 100 85 0 85"),
        .init("Sort", "M 50 0 L 96 47 4 47 M 4 53 L 96 53 50 100"),
        .init("Collate", "M 10 5 L 90 5 50 50 M 50 50 L 90 95 10 95"),
        .init("Loop Limit", "M 20 20 L 80 20 100 40 100 80 0 80 0 40"),
        .init("Off Page Connector", "M 10 0 L 90 0 90 65 50 100 10 65"),
        .init(
            "Summing Junction",
            """
            E 50 50 50 50
            H 50 43 A 50 50 43 229 82 H 57 50 A 50 50 43 319 82
            H 50 57 A 50 50 43 49 82 H 43 50 A 50 50 43 139 82
            """),
        .init(
            "Or Junction",
            """
            E 50 50 50 50
            H 46 46 A 50 50 43 186 78 H 54 46 A 50 50 43 276 78
            H 54 54 A 50 50 43 6 78 H 46 54 A 50 50 43 96 78
            """),
    ]

    private static let storageSymbols: [ShapeDrawing] = [
        .init(
            "Document",
            "M 0 10 L 100 10 100 80 C 75 66 65 66 50 80 C 35 94 25 94 0 80"),
        .init(
            "Multiple Documents",
            """
            M 0 28 L 76 28 76 80 C 57 68 49 68 38 80 C 27 92 19 92 0 80
            M 12 16 L 88 16 88 72 80 72 80 24 12 24
            M 24 4 L 100 4 100 60 92 60 92 12 24 12
            """),
        .init("Card", "M 24 20 L 100 20 100 80 0 80 0 44"),
        .init(
            "Punched Tape",
            """
            M 0 22 C 25 40 25 40 50 22 C 75 4 75 4 100 22 L 100 78 C 75 60 75 60 50 78 C 25 96 25 96 0 78
            """),
        .init(
            "Database",
            """
            E 50 15 45 15
            M 5 23 C 5 32 29 37 50 37 C 71 37 95 32 95 23 L 95 85 C 95 93 75 100 50 100 C 25 100 5 93 5 85
            """),
        .init(
            "Direct Access Storage",
            """
            M 84 20 C 78 20 72 33 72 50 C 72 67 78 80 84 80 L 14 80 C 6 80 0 67 0 50 C 0 33 6 20 14 20
            E 88 50 12 30
            """),
        .init(
            "Stored Data",
            "M 16 20 L 100 20 C 82 32 82 68 100 80 L 16 80 C 0 68 0 32 16 20"),
        .init(
            "Internal Storage",
            """
            M 0 10 L 14 10 14 24 0 24 M 18 10 L 100 10 100 24 18 24
            M 0 28 L 14 28 14 90 0 90 M 18 28 L 100 28 100 90 18 90
            """),
    ]
}
