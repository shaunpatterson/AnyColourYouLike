import Foundation

/// Draws the outline of a thing from words. What it returns is untrusted: `DrawnShape` checks it.
public protocol ShapeOutlineModel: Sendable {
    /// Why it cannot be used, in words for the person; `nil` when it can.
    var unavailableReason: String? { get }
    /// Outlines in a unit square, y down.
    func outline(of description: String) async throws -> [PathElement]
}

/// An outline from a model that has been found fit to put on a board.
public struct DrawnShape: Equatable, Sendable {
    public static let elementLimit = 400
    /// The least width, height and area worth keeping, as fractions of the unit square.
    private static let smallestSide = 0.03
    private static let smallestArea = 0.002
    /// How far outside the square rounding may put a point.
    private static let slack = 0.001

    /// Closed outlines touching all four sides of the unit square.
    public let path: [PathElement]
    /// Width over height, as it was drawn.
    public let aspect: Double

    /// `nil` unless `outline` is a bounded set of real areas inside the unit square.
    public init?(_ outline: [PathElement]) {
        guard (1...Self.elementLimit).contains(outline.count), case .move = outline[0],
            outline.flatMap(\.coordinates).allSatisfy({ $0.isFinite && (-Self.slack...1 + Self.slack).contains($0) })
        else { return nil }
        let closed = outline.subpaths.filter { Self.area($0) >= Self.smallestArea }
            .flatMap { $0.last == .close ? $0 : $0 + [.close] }
        let box = closed.bounds
        guard box.width >= Self.smallestSide, box.height >= Self.smallestSide else { return nil }
        let unit = Rect(x: 0, y: 0, width: 1, height: 1)
        path = closed.map { $0.mapped { box.map($0, to: unit) } }
        aspect = box.width / box.height
    }

    /// An ordinary shape, as large as fits in `box` without stretching.
    public func shape(in box: Rect) -> Shape {
        let width = min(box.width, box.height * aspect)
        let height = width / aspect
        let frame = Rect(x: box.midX - width / 2, y: box.midY - height / 2, width: width, height: height)
        return Shape(kind: .custom, frame: frame, path: path)
    }

    /// The area inside the control points, near enough to tell an outline from a line.
    private static func area(_ outline: [PathElement]) -> Double {
        let points = outline.flatMap(\.controls)
        let twice = zip(points, points.dropFirst() + points.prefix(1)).reduce(0) {
            $0 + $1.0.x * $1.1.y - $1.1.x * $1.0.y
        }
        return abs(twice) / 2
    }
}
