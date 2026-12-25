import Foundation

/// The arc being drawn with the compass. Going back over it does not rub it out.
struct CompassSweep {
    /// Nearer to a full circle than this, in radians, is one.
    private static let closing = Double.pi / 60
    /// A smaller arc comes from a press that was not meant to draw.
    private static let smallest = Double.pi / 180

    /// An empty stroke of the pen in hand, kept so that its grain stays the same.
    let ink: Stroke
    /// Which way the compass pointed at first, in radians.
    let start: Double
    /// Which way the pointer was when last seen.
    private var last: Double
    /// How far it is turned from `start`, and how far it has been either way.
    private var turned = 0.0
    private var low = 0.0
    private var high = 0.0

    init(_ ink: Stroke, from start: Double, pointer: Double) {
        (self.ink, self.start, last) = (ink, start, pointer)
    }

    var rotation: Double { start + turned }

    /// How much of the circle is drawn, in radians.
    var angle: Double { high - low >= 2 * .pi - Self.closing ? 2 * .pi : high - low }

    mutating func turn(to pointer: Double) {
        turned += (pointer - last).remainder(dividingBy: 2 * .pi)
        last = pointer
        // Once round is all there is to draw.
        guard angle < 2 * .pi else { return }
        (low, high) = (min(low, turned), max(high, turned))
    }

    mutating func turnAllTheWay() { high = low + 2 * .pi }

    func stroke(around centre: Point, radius: Double, with pens: PenSet) -> Stroke? {
        let whole = angle
        guard whole >= Self.smallest else { return nil }
        let count = max(2, Int((whole / GeometryEdge.step).rounded(.up)))
        var stroke = ink
        stroke.points = (0...count).map { i in
            let way = start + low + whole * Double(i) / Double(count)
            // As a hand would take about a second to go round.
            return pens.point(
                Point(x: centre.x + radius * cos(way), y: centre.y + radius * sin(way)), at: Double(i) / 180)
        }
        return stroke
    }
}
