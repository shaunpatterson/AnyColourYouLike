extension ShapeLibrary {
    private static let fastForward = ShapeOutline(script: "M 4 16 L 50 50 4 84 M 50 16 L 96 50 50 84").path
    private static let skipNext = ShapeOutline(
        script: "M 8 12 L 66 50 8 88 M 72 12 L 90 12 90 88 72 88"
    ).path
    private static let speaker = "M 2 34 L 22 34 48 10 48 90 22 66 2 66"

    static let mediaShapes: [ShapeDrawing] = [
        .init("Play", "M 16 4 L 94 50 16 96"),
        .init("Pause", "M 18 6 L 40 6 40 94 18 94 M 60 6 L 82 6 82 94 60 94"),
        .init("Stop", "R 9 9 82 82 6"),
        .init("Record", "E 50 50 48 48 O 50 50 37 37 E 50 50 26 26"),
        .init("Play Button", "E 50 50 50 50 H 36 25 L 77 50 36 75"),
        .init("Fast Forward", path: fastForward),
        .init("Rewind", path: ShapeOutline.mirrored(fastForward)),
        .init("Next Track", path: skipNext),
        .init("Previous Track", path: ShapeOutline.mirrored(skipNext)),
        .init("Eject", "M 50 8 L 94 62 6 62 M 6 74 L 94 74 94 92 6 92"),
        .init(
            "Speaker",
            """
            \(speaker)
            Z A 48 50 24 -48 96 A 48 50 14 48 -96
            Z A 48 50 48 -48 96 A 48 50 38 48 -96
            """),
        .init(
            "Muted Speaker", speaker + " M 58 36 L 65 29 76 43 87 29 94 36 83 50 94 64 87 71 76 57 65 71 58 64 69 50"),
        .init("Menu", "R 6 14 88 14 7 R 6 43 88 14 7 R 6 72 88 14 7"),
        .init(
            "Music Note",
            """
            M 42 10 L 84 0 84 21 52 29 52 81 C 52 92 42 100 30 100 C 20 100 14 94 14 87 C 14 77 24 70 34 70
            C 37 70 40 71 42 72
            """),
        .init(
            "Beamed Notes",
            """
            M 30 14 L 93 0 93 76 C 93 87 84 93 75 93 C 67 93 62 89 62 83 C 62 74 71 69 79 69
            C 81 69 83 69 85 70 L 85 24 38 34 38 84 C 38 95 29 100 20 100 C 12 100 7 96 7 90
            C 7 82 16 76 24 76 C 26 76 28 76 30 77
            """),
    ]
}
