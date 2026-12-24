import Foundation

/// How far the middle of a line lies to one side, as a share of its length: to the right of somebody who goes along
/// it, if positive.
public struct LineBend: Codable, Equatable, Sendable {
    private static let limits = -1.0...1.0
    private static let steps = 24

    public let share: Double

    /// `nil` for a line that is straight.
    init?(_ share: Double) {
        guard share.isFinite, share != 0 else { return nil }
        self.share = min(max(share, Self.limits.lowerBound), Self.limits.upperBound)
    }

    /// Whatever makes no sense is as good as straight.
    public init(from decoder: any Decoder) {
        let read = (try? decoder.singleValueContainer().decode(Double.self)) ?? 0
        share = Self(read)?.share ?? 0
    }

    public func encode(to encoder: any Encoder) throws {
        var value = encoder.singleValueContainer()
        try value.encode(share)
    }

    /// The point that pulls the curve to its side.
    func pull(from a: Point, to b: Point) -> Point {
        let along = b - a
        return Point(x: (a.x + b.x) / 2 - 2 * share * along.y, y: (a.y + b.y) / 2 + 2 * share * along.x)
    }

    func curve(from a: Point, to b: Point) -> [Point] {
        let top = pull(from: a, to: b)
        return (0...Self.steps).map { i in
            let t = Double(i) / Double(Self.steps)
            let u = 1 - t
            return Point(
                x: u * u * a.x + 2 * u * t * top.x + t * t * b.x, y: u * u * a.y + 2 * u * t * top.y + t * t * b.y)
        }
    }
}

public extension Connector {
    /// Where its label is: half way along.
    var middle: Point {
        let line = polyline
        // The middle pair straddles the middle of every route.
        let (a, b) = (line[(line.count - 1) / 2], line[line.count / 2])
        return Point(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2)
    }
}
