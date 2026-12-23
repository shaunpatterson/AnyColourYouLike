import Foundation

extension ShapeLibrary {
    private static let rightArrow = ShapeOutline(
        script: "M 0 32 L 55 32 55 8 100 50 55 92 55 68 0 68"
    ).path
    private static let cornerArrow = ShapeOutline(script: "M 100 0 L 100 70 80 50 30 100 0 70 50 20 30 0").path
    private static let chevron = ShapeOutline(script: "M 0 0 L 55 0 100 50 55 100 0 100 45 50").path

    static let arrowShapes: [ShapeDrawing] = straightArrows + routedArrows

    private static let straightArrows: [ShapeDrawing] = [
        .init("Arrow Right", path: rightArrow),
        .init("Arrow Left", path: ShapeOutline.mirrored(rightArrow)),
        .init("Arrow Down", path: ShapeOutline.turned(rightArrow)),
        .init("Arrow Up", path: ShapeOutline.flipped(ShapeOutline.turned(rightArrow))),
        .init("Arrow Up Right", path: cornerArrow),
        .init("Arrow Up Left", path: ShapeOutline.mirrored(cornerArrow)),
        .init("Arrow Down Right", path: ShapeOutline.flipped(cornerArrow)),
        .init("Arrow Down Left", path: ShapeOutline.mirrored(ShapeOutline.flipped(cornerArrow))),
        .init("Double Arrow", "M 0 50 L 30 12 30 34 70 34 70 12 100 50 70 88 70 66 30 66 30 88"),
        .init("Double Arrow Vertical", "M 50 0 L 88 30 66 30 66 70 88 70 50 100 12 70 34 70 34 30 12 30"),
        .init(
            "Four Way Arrow",
            """
            M 50 0 L 68 20 58 20 58 42 80 42 80 32 100 50 80 68 80 58 58 58 58 80 68 80 50 100 32 80 42 80
            42 58 20 58 20 68 0 50 20 32 20 42 42 42 42 20 32 20
            """),
        .init(
            "Three Way Arrow",
            "M 50 0 L 74 26 60 26 60 54 76 54 76 42 100 66 76 90 76 78 24 78 24 90 0 66 24 42 24 54 40 54 40 26 26 26"),
        .init("Chevron Right", path: chevron),
        .init("Chevron Left", path: ShapeOutline.mirrored(chevron)),
        .init(
            "Double Chevron",
            "M 4 0 L 30 0 65 50 30 100 4 100 39 50 M 39 0 L 65 0 100 50 65 100 39 100 74 50"),
        .init("Signpost Arrow", "M 0 15 L 68 15 100 50 68 85 0 85"),
        .init("Notched Arrow", "M 0 32 L 55 32 55 8 100 50 55 92 55 68 0 68 18 50"),
        .init(
            "Striped Arrow",
            "M 0 32 L 6 32 6 68 0 68 M 11 32 L 22 32 22 68 11 68 M 27 32 L 55 32 55 8 100 50 55 92 55 68 27 68"),
        .init("Block Arrow", "M 0 18 L 50 18 50 0 100 50 50 100 50 82 0 82"),
        .init("Slim Arrow", "M 0 45 L 72 45 60 22 100 50 60 78 72 55 0 55"),
        .init("Arrowhead", "M 0 0 L 100 50 0 100 25 50"),
        .init("Pointer", "M 15 0 L 85 65 53 66 70 94 55 100 39 70 15 92"),
    ]

    private static let routedArrows: [ShapeDrawing] = [
        .init(
            "Bent Arrow",
            "M 0 100 L 0 45 Q 0 20 25 20 L 65 20 65 0 100 32 65 64 65 44 30 44 Q 24 44 24 50 L 24 100"),
        .init(
            "Return Arrow", "M 100 0 L 100 72 36 72 36 96 0 60 36 24 36 48 76 48 76 0"),
        .init(
            "U Turn Arrow",
            "M 5 100 A 40 40 35 180 180 L 75 62 92 62 65 92 38 62 55 62 A 40 40 15 0 -180 L 25 100"),
        .init(
            "Curved Arrow",
            "M 0 100 C 0 45 35 22 65 22 L 65 0 100 34 65 68 65 46 C 45 46 26 60 26 100"),
        .init(
            "Split Arrow",
            """
            M 40 100 L 40 60 Q 40 46 22 40 L 17 54 0 20 34 6 29 20 Q 44 26 50 38 Q 56 26 71 20 L 66 6 100 20
            83 54 78 40 Q 60 46 60 60 L 60 100
            """),
        .init(
            "Merge Arrow",
            """
            M 40 40 L 24 40 50 0 76 40 60 40 60 52 Q 62 68 88 86 L 74 100 Q 56 84 50 72 Q 44 84 26 100
            L 12 86 Q 38 68 40 52
            """),
        .init("Circular Arrow", path: arcArrows([0], sweep: 270)),
        .init("Cycle Arrows", path: arcArrows([180, 0], sweep: 135)),
    ]

    /// Curved arrows going clockwise round the middle of the grid, one starting at each of `starts`.
    static func arcArrows(_ starts: [Double], sweep: Double) -> [PathElement] {
        var outline = ShapeOutline()
        let center = Point(x: 50, y: 50)
        for start in starts {
            let end = start + sweep
            outline.move(to: ShapeOutline.polar(center, 41, start), hole: false)
            outline.arc(center, Point(x: 41, y: 41), from: start, sweep: sweep)
            outline.line(to: ShapeOutline.polar(center, 50, end))
            outline.line(to: ShapeOutline.polar(center, 34, end + 32))
            outline.line(to: ShapeOutline.polar(center, 18, end))
            outline.arc(center, Point(x: 27, y: 27), from: end, sweep: -sweep)
        }
        return outline.path
    }
}
