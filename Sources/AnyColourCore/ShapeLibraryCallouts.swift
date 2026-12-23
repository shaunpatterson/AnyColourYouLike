import Foundation

extension ShapeLibrary {
    private static let roundedBubble = """
        M 14 5 L 86 5 Q 100 5 100 19 L 100 58 Q 100 72 86 72 L 45 72 18 97 24 72 L 14 72 Q 0 72 0 58
        L 0 19 Q 0 5 14 5
        """
    private static let ovalBubble = "B 50 42 50 38 128 334 L 12 98"
    private static let sideBubble = ShapeOutline(script: "M 30 8 L 100 8 100 92 30 92 30 68 0 50 30 32").path
    private static let arrowCallout = ShapeOutline(
        script: "M 0 10 L 62 10 62 38 78 38 78 22 100 50 78 78 78 62 62 62 62 90 0 90"
    ).path

    static let calloutShapes: [ShapeDrawing] = bubbles + pointingCallouts

    private static let bubbles: [ShapeDrawing] = [
        .init("Speech Bubble", "M 0 5 L 100 5 100 72 45 72 18 97 24 72 0 72"),
        .init("Rounded Speech Bubble", roundedBubble),
        .init(
            "Rounded Speech Bubble Right",
            path: ShapeOutline.mirrored(ShapeOutline(script: roundedBubble).path)),
        .init("Oval Speech Bubble", ovalBubble),
        .init("Oval Speech Bubble Right", path: ShapeOutline.mirrored(ShapeOutline(script: ovalBubble).path)),
        .init("Centred Speech Bubble", "M 0 5 L 100 5 100 70 62 70 50 95 38 70 0 70"),
        .init(
            "Thought Bubble",
            """
            M 24 70 C 10 70 2 62 2 52 C 2 44 8 37 17 36 C 16 24 27 15 39 18 C 44 8 53 4 62 6
            C 75 8 82 17 82 28 C 93 29 100 38 100 49 C 100 61 90 70 76 70
            E 24 83 8 8 E 10 95 5 5
            """),
        .init(
            "Quote Bubble",
            """
            \(roundedBubble)
            H 27 24 L 45 24 45 40 36 55 28 55 34 40 27 40
            H 55 24 L 73 24 73 40 64 55 56 55 62 40 55 40
            """),
        .init("Typing Bubble", ovalBubble + " O 27 42 8 8 O 50 42 8 8 O 73 42 8 8"),
        .init(
            "Chat Bubbles",
            """
            M 0 4 L 66 4 66 32 30 32 30 56 24 56 8 70 11 56 0 56
            M 36 38 L 100 38 100 82 90 82 93 98 74 82 36 82
            """),
        .init("Shout", path: shout()),
    ]

    private static let pointingCallouts: [ShapeDrawing] = [
        .init("Left Pointer Bubble", path: sideBubble),
        .init("Right Pointer Bubble", path: ShapeOutline.mirrored(sideBubble)),
        .init("Right Arrow Callout", path: arrowCallout),
        .init("Left Arrow Callout", path: ShapeOutline.mirrored(arrowCallout)),
        .init("Down Arrow Callout", path: ShapeOutline.turned(arrowCallout)),
        .init("Up Arrow Callout", path: ShapeOutline.flipped(ShapeOutline.turned(arrowCallout))),
        .init("Line Callout", "M 30 4 L 100 4 100 52 30 52 M 34 51 L 43 51 6 99 0 95"),
    ]

    /// A jagged oval with one long spike for the tail.
    private static func shout() -> [PathElement] {
        var outline = ShapeOutline()
        let spikes = 14
        outline.polygon(
            (0..<spikes * 2).map { index in
                let outer = index.isMultiple(of: 2)
                let radius = index == 10 ? 76.0 : outer ? (index.isMultiple(of: 4) ? 52 : 46) : 34
                return ShapeOutline.polar(Point(x: 50, y: 50), radius, Double(index) * 180 / Double(spikes))
            }, hole: false)
        return outline.fitted.path
    }
}
