import Foundation

/// A set square, protractor or compass lying on the canvas, to draw along or with.
///
/// It belongs to whoever is drawing, like the pen in hand, and never to the board: it is not saved, sent, exported or
/// undone. Set squares and the protractor keep their size on screen, so that they can be read at any zoom; what they
/// measure is the board. The compass is as wide as the circle it draws.
public struct GeometryTool: Equatable, Sendable {
    public enum Kind: CaseIterable, Sendable {
        case setSquare45, setSquare60, protractor, compass
    }

    /// What can be taken hold of.
    public enum Part: Sendable {
        /// Moves it.
        case body
        case turn
        /// Of the protractor.
        case arm
        /// The end of the compass that draws.
        case pen
        /// Opens and closes the compass, and turns it without drawing.
        case opening
    }

    public static let protractorRadius = 170.0
    /// From the end of the compass to the grip that draws, and to the one that opens it, in view points. No two grips
    /// are nearer than a fingertip is wide, even with the compass closed.
    public static let penReach = 44.0
    public static let openingReach = 92.0
    private static let armReach = 34.0

    public let kind: Kind
    /// On the board: the right angle of a set square, the middle of a protractor's baseline, or a compass's needle.
    public var place: Point
    /// In radians, clockwise as the board turns things.
    public var rotation = 0.0
    /// From the baseline of the protractor to its arm, in degrees, anticlockwise as in geometry.
    public var arm = 45.0 { didSet { arm = min(180, max(0, arm)) } }
    /// How far the compass is open, in board units.
    public var radius: Double

    public init(_ kind: Kind, at place: Point, radius: Double) {
        (self.kind, self.place, self.radius) = (kind, place, radius)
    }

    /// Degrees it is turned, anticlockwise as in geometry.
    public var turned: Double {
        get {
            let degrees = (-rotation * 180 / .pi).truncatingRemainder(dividingBy: 360)
            // Not 360°, and not "-0°".
            return abs(degrees) < 0.001 || abs(degrees) > 359.999 ? 0 : degrees < 0 ? degrees + 360 : degrees
        }
        set { rotation = -newValue * .pi / 180 }
    }

    // MARK: Shape, in view points along its own axes with `place` in the middle of them

    /// The corners of a set square, the right angle first.
    public var corners: [Point] {
        let (base, side): (Double, Double)
        switch kind {
        case .setSquare45: (base, side) = (240, 240)
        case .setSquare60: (base, side) = (290, 290 / 3.0.squareRoot())
        case .protractor, .compass: return []
        }
        return [.zero, Point(x: base, y: 0), Point(x: 0, y: -side)]
    }

    /// The middles of the parts that are taken hold of by themselves.
    public func grips(zoom: Double) -> [(part: Part, middle: Point)] {
        switch kind {
        case .setSquare45, .setSquare60:
            let sum = corners.reduce(.zero, +)
            return [(.turn, Point(x: sum.x / 3, y: sum.y / 3))]
        case .protractor:
            let end = Point(x: Self.protractorRadius + Self.armReach, y: 0)
            return [(.arm, end.rotated(by: -arm * .pi / 180, around: .zero)), (.turn, Point(x: -136, y: 36))]
        case .compass:
            let end = radius * zoom
            return [(.pen, Point(x: end + Self.penReach, y: 0)), (.opening, Point(x: end + Self.openingReach, y: 0))]
        }
    }

    /// What is at `p`, for something that reaches `slop` around it.
    func part(at p: Point, zoom: Double, slop: Double) -> Part? {
        let near = grips(zoom: zoom).map { ($0.part, $0.middle.distance(to: p)) }.min { $0.1 < $1.1 }
        if let near, near.1 <= slop { return near.0 }
        switch kind {
        case .setSquare45, .setSquare60: return p.isInside(corners) ? .body : nil
        case .protractor: return p.y <= 0 && p.distance(to: .zero) <= Self.protractorRadius ? .body : nil
        case .compass:
            let end = Point(x: radius * zoom, y: 0)
            // The point of the pen draws as well, unless it is as good as at the needle.
            if end.x >= Self.penReach, end.distance(to: p) <= slop { return .pen }
            return distance(from: p, toSegment: .zero, end) <= slop ? .body : nil
        }
    }

    /// What ink follows, on the board.
    func edges(zoom: Double) -> [GeometryEdge] {
        let reach = Self.protractorRadius
        switch kind {
        case .setSquare45, .setSquare60:
            let ends = corners.map { toBoard($0, zoom: zoom) }
            return [.line(ends[0], ends[1]), .line(ends[0], ends[2]), .line(ends[1], ends[2])]
        case .protractor:
            let tip = Point(x: reach, y: 0).rotated(by: -arm * .pi / 180, around: .zero)
            return [
                .line(toBoard(Point(x: -reach, y: 0), zoom: zoom), toBoard(Point(x: reach, y: 0), zoom: zoom)),
                .line(place, toBoard(tip, zoom: zoom)),
                .halfCircle(centre: place, radius: reach / zoom, turn: rotation),
            ]
        case .compass: return []
        }
    }

    // MARK: Places

    public func toBoard(_ p: Point, zoom: Double) -> Point {
        place + Point(x: p.x / zoom, y: p.y / zoom).rotated(by: rotation, around: .zero)
    }

    func toOwn(_ p: Point, zoom: Double) -> Point {
        let d = (p - place).rotated(by: -rotation, around: .zero)
        return Point(x: d.x * zoom, y: d.y * zoom)
    }
}
