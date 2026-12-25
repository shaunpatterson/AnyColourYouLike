import Foundation

/// What lengths on a picture stand for, such as a map, a floor plan or a page of a PDF.
///
/// It belongs to the whole source, however much of that is shown and however it is stretched, turned or mirrored on
/// the board. So nothing that is done to the picture there can make it wrong.
public struct PictureScale: Codable, Equatable, Sendable {
    public enum Corner: String, Codable, CaseIterable, Sendable {
        case topLeft, topRight, bottomLeft, bottomRight
    }

    /// From something under a microscope to more than once around the Earth, in meters.
    static let sizes = 1e-6...1e9

    /// Meters from one side of the source to the other, and from its top to its bottom.
    public private(set) var width: Double
    public private(set) var height: Double
    /// What lengths are written in.
    public var unit: BoardScale.Unit
    /// Where a bar of a round length is drawn on the picture, if at all.
    public var bar: Corner?

    /// `nil` for what no picture can show.
    public init?(width: Double, height: Double, unit: BoardScale.Unit, bar: Corner? = nil) {
        guard Self.sizes.contains(width), Self.sizes.contains(height) else { return nil }
        (self.width, self.height, self.unit, self.bar) = (width, height, unit, bar)
    }

    /// Board files come from anywhere, and from newer versions of the app, which may have more units and places.
    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        let read = try Self(
            width: values.decode(Double.self, forKey: .width), height: values.decode(Double.self, forKey: .height),
            unit: (try? values.decode(BoardScale.Unit.self, forKey: .unit)) ?? .meters,
            bar: try? values.decode(Corner.self, forKey: .bar))
        guard let read else {
            throw DecodingError.dataCorruptedError(forKey: .width, in: values, debugDescription: "No such size")
        }
        self = read
    }

    /// Follows the pixels through a quarter turn.
    public mutating func turnQuarter() { (width, height) = (height, width) }

    /// A length in words, such as "1.25 km". `detail` is how many meters a step of one point on the board is, which
    /// no figure needs to tell apart any further.
    func text(_ meters: Double, detail: Double, locale: Locale) -> String {
        "\(number(meters, detail, locale)) \(unit.symbol)"
    }

    func number(_ meters: Double, _ detail: Double, _ locale: Locale) -> String {
        let digits = BoardScale.digits(toTellApart: unit.meters / detail)
        return (meters / unit.meters).formatted(.number.locale(locale).precision(.fractionLength(0...digits)))
    }
}

/// A picture on the board that has a scale, to measure by.
public struct Ground: Equatable, Sendable {
    public let item: Item
    let scale: PictureScale
    public var unit: BoardScale.Unit { scale.unit }
    /// The ends of a line drawn up to the very edge are on the picture.
    private static let slack = 0.5

    init?(_ item: Item) {
        guard case .picture(let picture) = item.content, let known = picture.scale, PagePlacement(item) != nil
        else { return nil }
        (self.item, scale) = (item, known)
    }

    func holds(_ p: Point) -> Bool {
        item.frame.insetBy(-Self.slack).contains(p.rotated(by: -item.rotation, around: item.frame.center))
    }

    /// Meters from one point of the board to the next, and so on.
    public func length(along points: [Point]) -> Double {
        guard let place = PagePlacement(item) else { return 0 }
        let onSource = points.map(place.toPage)
        return zip(onSource, onSource.dropFirst()).reduce(0) { $0 + scale.meters(from: $1.0, to: $1.1) }
    }

    /// The same in words.
    public func text(along points: [Point], locale: Locale = .current) -> String {
        let (meters, detail) = measured(points)
        return scale.text(meters, detail: detail, locale: locale)
    }

    /// The sides of a box, such as "200 × 150 m".
    func text(_ box: Rect, locale: Locale) -> String {
        let (across, down) = (measured([box.corner(.topLeft), box.corner(.topRight)]), measured(box.leftSide))
        let width = scale.number(across.meters, across.detail, locale)
        return "\(width) × \(scale.text(down.meters, detail: down.detail, locale: locale))"
    }

    /// How long a line that goes straight from one point to the other has to be on the board to be so many meters.
    public func boardLength(of meters: Double, from start: Point, to end: Point) -> Double? {
        let length = meters / measured([start, end]).detail
        return length > 0 && length <= BoardScale.longest ? length : nil
    }

    /// Meters, and how many of them go into a point of the board in that direction.
    private func measured(_ points: [Point]) -> (meters: Double, detail: Double) {
        let meters = length(along: points)
        let shown = zip(points, points.dropFirst()).reduce(0) { $0 + $1.0.distance(to: $1.1) }
        // A line of no length goes in no direction.
        return meters > 0 && shown > 0 ? (meters, meters / shown) : (0, scale.width / item.frame.width)
    }
}

extension PictureScale {
    /// Between two places on the source, in unit coordinates.
    func meters(from a: Point, to b: Point) -> Double { hypot((b.x - a.x) * width, (b.y - a.y) * height) }
}

private extension Rect {
    func corner(_ handle: Handle) -> Point { handle.point(in: self) }
    var leftSide: [Point] { [corner(.topLeft), corner(.bottomLeft)] }
}

public extension Board {
    /// The pictures with a scale that can be seen, front to back.
    package var grounds: [Ground] {
        items.reversed().compactMap { item in
            guard case .picture(let picture) = item.content, picture.scale != nil, isVisible(item) else { return nil }
            return Ground(item)
        }
    }

    /// What a line with those ends is measured by.
    func ground(under line: Connector) -> Ground? { grounds.under(line) }
}

package extension [Ground] {
    /// The picture that all of the points are on, going by the one in front. `nil` when some are beside it: then
    /// they are not on one map.
    func under(_ points: [Point]) -> Ground? {
        for ground in self {
            let held = points.count(where: ground.holds)
            if held > 0 { return held == points.count ? ground : nil }
        }
        return nil
    }

    func under(_ line: Connector) -> Ground? { isEmpty ? nil : under([line.start.point, line.end.point]) }
}

public extension Editor {
    /// The one picture that is selected, if it may be changed.
    var selectedPicture: (id: UUID, picture: Picture)? {
        guard selection.count == 1, let item = selectedItems.first, board.isEditable(item),
            case .picture(let picture) = item.content
        else { return nil }
        return (item.id, picture)
    }

    /// `nil` takes the scale away.
    func setPictureScale(_ scale: PictureScale?, of id: UUID) {
        update(id) { content in
            guard case .picture(var picture) = content else { return }
            picture.scale = scale
            content = .picture(picture)
        }
    }

    /// Draws a bar in a corner of a picture that has a scale, or none.
    func setScaleBar(_ corner: PictureScale.Corner?, of id: UUID) {
        guard let item = item(id), case .picture(let picture) = item.content, var scale = picture.scale else { return }
        scale.bar = corner
        setPictureScale(scale, of: id)
    }
}
