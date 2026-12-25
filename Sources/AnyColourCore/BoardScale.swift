import Foundation

/// What lengths on a board stand for: a unit, and how much larger the real thing is than the drawing.
public struct BoardScale: Codable, Equatable, Sendable {
    public enum Unit: String, Codable, CaseIterable, Sendable {
        case points, millimeters, centimeters, meters, kilometers, inches, feet, miles

        /// Points in one unit, printed at full size.
        var points: Double {
            switch self {
            case .points: 1
            case .millimeters: 72 / 25.4
            case .centimeters: 72 / 2.54
            case .meters: 72 / 0.0254
            case .kilometers: 72 / 0.0000254
            case .inches: 72
            case .feet: 864
            case .miles: 864 * 5_280
            }
        }

        /// Meters in one unit.
        package var meters: Double { points * 0.0254 / 72 }

        public var symbol: String {
            switch self {
            case .points: "pt"
            case .millimeters: "mm"
            case .centimeters: "cm"
            case .meters: "m"
            case .kilometers: "km"
            case .inches: "in"
            case .feet: "ft"
            case .miles: "mi"
            }
        }

        /// As people type it, also with the marks for feet and inches.
        init?(typed: String) {
            let known: [String: Self] = [
                "'": .feet, "′": .feet, "\"": .inches, "″": .inches, "”": .inches, "’": .feet, "pts": .points,
            ]
            guard let found = known[typed] ?? Self.allCases.first(where: { $0.symbol == typed }) else { return nil }
            self = found
        }
    }

    /// From maps to parts of a watch.
    public static let ratios = 0.001...1_000_000.0

    public var unit: Unit
    /// 50 for a drawing at 1:50.
    public var ratio: Double { didSet { ratio = Self.sound(ratio) } }

    public init(unit: Unit, ratio: Double = 1) { (self.unit, self.ratio) = (unit, Self.sound(ratio)) }

    /// Board files come from anywhere, and from newer versions of the app: whatever makes no sense is full size.
    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        unit = (try? values.decode(Unit.self, forKey: .unit)) ?? .points
        ratio = Self.sound((try? values.decode(Double.self, forKey: .ratio)) ?? 1)
    }

    private static func sound(_ ratio: Double) -> Double {
        ratio.isFinite && ratio > 0 ? min(max(ratio, ratios.lowerBound), ratios.upperBound) : 1
    }

    /// Board units to one unit of the real thing.
    private var step: Double { unit.points / ratio }
    /// Enough to tell lengths apart that differ by a point on the board, whatever the scale.
    private var digits: Int { Self.digits(toTellApart: step) }

    /// The decimals to write when a unit is so many of the smallest steps.
    static func digits(toTellApart steps: Double) -> Int { min(max(Int(log10(steps).rounded(.up)), 0), 9) }

    // MARK: Lengths in words

    /// A length on the board, such as "2.5 m".
    public func text(_ length: Double, locale: Locale = .current) -> String {
        "\(number(length, locale)) \(unit.symbol)"
    }

    /// Such as "4 × 2.5 m".
    public func text(_ width: Double, by height: Double, locale: Locale = .current) -> String {
        "\(number(width, locale)) × \(number(height, locale)) \(unit.symbol)"
    }

    /// The length without its unit, for marks along a ruler.
    public func number(_ length: Double, _ locale: Locale) -> String {
        (length / step).formatted(.number.locale(locale).precision(.fractionLength(0...digits)))
    }

    /// No board is anywhere near this long, and past it neither other devices nor board files take a number.
    static let longest = 1e6

    /// The length on the board of what somebody typed: "2.5", "250 cm" or "8 ft 2 in". `nil` if it is not a length,
    /// or not one that fits on a board.
    public func length(_ typed: String, locale: Locale = .current) -> Double? {
        guard let points = Self.read(typed, in: unit, locale)?.points else { return nil }
        let length = points / ratio
        return length > 0 && length <= Self.longest ? length : nil
    }

    /// The real length that somebody typed, in meters, and the unit it begins with, or `unit` if it names none.
    public static func meters(
        _ typed: String, in unit: Unit, locale: Locale = .current
    ) -> (meters: Double, unit: Unit)? {
        guard let read = read(typed, in: unit, locale), read.points > 0 else { return nil }
        return (read.points * Unit.points.meters, read.unit)
    }

    private static func read(_ typed: String, in unit: Unit, _ locale: Locale) -> (points: Double, unit: Unit)? {
        var total = 0.0
        var first: Unit?
        var rest = Substring(typed.lowercased().trimmingCharacters(in: .whitespaces))
        guard !rest.isEmpty else { return nil }
        while !rest.isEmpty {
            let figures = rest.prefix { $0.isNumber || ".,".contains($0) }
            rest = rest.dropFirst(figures.count).drop(while: \.isWhitespace)
            let name = rest.prefix { !$0.isNumber && !$0.isWhitespace }
            rest = rest.dropFirst(name.count).drop(while: \.isWhitespace)
            guard let value = try? Double(String(figures), format: .number.locale(locale)), value.isFinite, value >= 0,
                let given = name.isEmpty ? unit : Unit(typed: String(name))
            else { return nil }
            total += value * given.points
            first = first ?? given
        }
        return (total, first ?? unit)
    }

    // MARK: Paper

    /// How far apart the lines of the paper are, near enough together to draw by.
    public var gridSpacing: Double { spacing(least: 14) }

    /// The shortest round length of at least `least`: 1, 2 or 5 times a power of ten of the unit.
    public func spacing(least: Double) -> Double {
        var size = pow(10, (log10(least / step)).rounded(.down))
        for factor in [1.0, 2, 5, 10] where size * factor * step >= least {
            size *= factor
            break
        }
        return size * step
    }
}

public extension Board {
    static let gridSpacing = 20.0

    /// How far apart the lines of the paper are, and what snapping to them snaps to.
    var gridSpacing: Double { scale?.gridSpacing ?? Self.gridSpacing }

    /// The item as it is drawn, with the length of a line written on it if that is wanted.
    ///
    /// `grounds` are those of the board, for a caller with many lines.
    func captioned(_ item: Item) -> Item { captioned(item, on: nil) }

    package func captioned(_ item: Item, on grounds: [Ground]?) -> Item {
        guard case .connector(var line) = item.content, line.showsLength == true else { return item }
        line.label = line.caption(scale, on: (grounds ?? self.grounds).under(line))
        var shown = item
        shown.content = .connector(line)
        return shown
    }
}

public extension Connector {
    /// From one end to the other along the line.
    var length: Double { zip(polyline, polyline.dropFirst()).reduce(0) { $0 + $1.0.distance(to: $1.1) } }

    /// The words on the line: its label, its length, or both.
    func caption(_ scale: BoardScale?, on ground: Ground? = nil) -> String? {
        guard showsLength == true else { return label }
        let measure = ground?.text(along: polyline) ?? (scale ?? BoardScale(unit: .points)).text(length)
        return label.map { $0.isEmpty ? measure : "\($0), \(measure)" } ?? measure
    }
}

public extension Editor {
    func setScale(_ scale: BoardScale?) { change { $0.scale = scale } }

    /// Makes the selection so wide or high, from its top left corner.
    func setSelectionSize(width: Double?, height: Double?, keepingProportions: Bool) {
        // A turned item is measured across itself, not across the board.
        guard let old = selection.count == 1 ? selectedItems.first?.frame : selectionFrame, old.width > 0,
            old.height > 0
        else { return }
        var next = Rect(x: old.x, y: old.y, width: width ?? old.width, height: height ?? old.height)
        if keepingProportions {
            let factor = width.map { $0 / old.width } ?? height.map { $0 / old.height } ?? 1
            (next.width, next.height) = (old.width * factor, old.height * factor)
        }
        let sizes = 0.0.nextUp...BoardScale.longest
        guard sizes.contains(next.width), sizes.contains(next.height) else { return }
        if selection.count == 1, selectedItems.first?.rotation != 0 {
            setFrame(next)
        } else {
            resize(to: next)
        }
    }

    /// Puts the end of a line so far from its start, in whatever direction it goes or, given `angle`, in that one:
    /// degrees, anticlockwise from the right as in geometry. An end attached to something stays with it.
    func setLine(_ id: UUID, length: Double?, angle: Double?) {
        // "nan" and "∞" are read as numbers too.
        guard angle?.isFinite != false else { return }
        update(id) { content in
            guard case .connector(var line) = content, line.end.item == nil else { return }
            let along = line.end.point - line.start.point
            let turn = angle.map { -$0 * .pi / 180 } ?? atan2(along.y, along.x)
            let reach = length ?? line.start.point.distance(to: line.end.point)
            line.end.point = Point(
                x: line.start.point.x + reach * cos(turn), y: line.start.point.y + reach * sin(turn))
            content = .connector(line)
        }
    }
}

public extension CanvasController {
    /// What is being drawn, resized or turned just now, in the board's own units or those of the picture under it.
    var measurement: String? {
        let scale = editor.board.scale
        // A map is no measure of itself.
        var grounds: [Ground] { editor.board.grounds.filter { !editor.selection.contains($0.item.id) } }
        func size(_ box: Rect?) -> String? {
            guard let box else { return nil }
            return grounds.under(box.corners)?.text(box, locale: .current) ?? scale?.text(box.width, by: box.height)
        }
        func words(for line: Connector) -> String? {
            let length = grounds.under(line)?.text(along: line.polyline) ?? scale?.text(line.length)
            return length.map { "\($0), \(Self.degrees(line.angle))" }
        }
        switch drag {
        case .create: return size(marquee)
        case .resize: return size(editor.selectionFrame)
        case .connect: return connectorPreview.flatMap(words)
        case .end: return (singleLine?.line).flatMap(words)
        case .room(let room): return room.shift == 0 ? nil : scale?.text(abs(room.shift))
        case .rotate where scale != nil: return editor.selectedItems.first.map { Self.degrees($0.rotation * 180 / .pi) }
        default: return nil
        }
    }

    private static func degrees(_ angle: Double) -> String {
        angle.formatted(.number.precision(.fractionLength(0...1))) + "°"
    }
}

public extension Connector {
    /// Degrees from start to end, anticlockwise from the right as in geometry.
    var angle: Double {
        let along = end.point - start.point
        let degrees = atan2(-along.y, along.x) * 180 / .pi
        // Not "-0°".
        return abs(degrees) < 0.05 ? 0 : degrees < 0 ? degrees + 360 : degrees
    }
}
