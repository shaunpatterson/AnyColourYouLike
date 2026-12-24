import Foundation

/// The lines printed on a page. The name is kept as it is in the file, so that a page made by a newer version keeps
/// lines this one does not know.
public struct Ruling: RawRepresentable, Codable, Hashable, Sendable {
    public let rawValue: String

    public init(rawValue: String) { self.rawValue = rawValue }

    public static let lined = Self(rawValue: "lined")
    public static let grid = Self(rawValue: "grid")
    /// Room for keywords on the left, for notes on the right, and for a summary at the bottom.
    public static let cornell = Self(rawValue: "cornell")

    /// Pale enough to write over, on a light and on a dark canvas.
    public static let color = RGBA(r: 0.42, g: 0.55, b: 0.75, a: 0.55)
    public static let lineWidth = 0.75

    public static let all = [lined, grid, cornell]

    /// Eight millimetres, as in a college notebook.
    private static let lineSpacing = 8 * 72 / 25.4
    private static let gridSpacing = 5 * 72 / 25.4
    /// A damaged file may have a page larger than the world.
    private static let lineLimit = 400.0

    /// The lines on a page at `box`, each from one end to the other.
    public func lines(in box: Rect) -> [(from: Point, to: Point)] {
        guard box.width > 0, box.height > 0, box.width < 1e9, box.height < 1e9 else { return [] }
        switch self {
        case .lined:
            // Room at the top for a title, as on paper.
            return Self.across(box, from: box.y + 3 * Self.lineSpacing, every: Self.lineSpacing, until: box.maxY)
        case .grid:
            return Self.across(box, from: box.y + Self.gridSpacing, every: Self.gridSpacing, until: box.maxY)
                + Self.across(
                    Rect(x: box.y, y: box.x, width: box.height, height: box.width), from: box.x + Self.gridSpacing,
                    every: Self.gridSpacing, until: box.maxX
                )
                .map { (Point(x: $0.from.y, y: $0.from.x), Point(x: $0.to.y, y: $0.to.x)) }
        case .cornell:
            let (top, bottom, cue) = (box.y + box.height * 0.09, box.maxY - box.height * 0.18, box.x + box.width * 0.29)
            let notes = Rect(x: cue, y: top, width: box.maxX - cue, height: bottom - top)
            return [
                (Point(x: box.x, y: top), Point(x: box.maxX, y: top)),
                (Point(x: box.x, y: bottom), Point(x: box.maxX, y: bottom)),
                (Point(x: cue, y: top), Point(x: cue, y: bottom)),
            ] + Self.across(notes, from: top + Self.lineSpacing, every: Self.lineSpacing, until: bottom - 1)
        default: return []
        }
    }

    private static func across(
        _ box: Rect, from start: Double, every spacing: Double, until end: Double
    ) -> [(from: Point, to: Point)] {
        let step = max(spacing, box.height / lineLimit)
        return stride(from: start, to: end, by: step).map { y in (Point(x: box.x, y: y), Point(x: box.maxX, y: y)) }
    }
}
