import Foundation

/// From one number to a larger one, on an axis.
public struct GraphSpan: Codable, Hashable, Sendable {
    public let from: Double
    public let to: Double

    private static let largest = 1e12
    /// No larger number can be read from a board; see `BoardStore.isBounded`.
    private static let largestKept = 1e9
    /// Any closer together, and the numbers beside the axis would all look the same.
    private static let closest = 1e-6

    /// What there is to see of most of the curves drawn at school.
    static let usual = Self(checked: -10, 10)

    var size: Double { to - from }

    private init(checked from: Double, _ to: Double) { (self.from, self.to) = (from, to) }

    /// `nil` for what no axis can show, and for what could not be saved.
    public init?(_ from: Double, _ to: Double) {
        guard max(from.magnitude, to.magnitude) <= Self.largestKept else { return nil }
        self.init(fitting: from, to)
    }

    /// The same for an axis that is worked out anew each time.
    init?(fitting from: Double, _ to: Double) {
        let furthest = max(from.magnitude, to.magnitude)
        guard furthest <= Self.largest, to - from >= max(furthest * Self.closest, 1e-9) else { return nil }
        self.init(checked: from, to)
    }

    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        guard
            let span = Self(try values.decode(Double.self, forKey: .from), try values.decode(Double.self, forKey: .to))
        else {
            throw DecodingError.dataCorruptedError(forKey: .to, in: values, debugDescription: "not a span")
        }
        self = span
    }
}

/// Makes a shape a graph of the formulas in its text, one on each line.
///
/// The formulas are the text itself, so that whatever reads text reads them too: search, the outline, other formats,
/// and versions of the app that know nothing of graphs, which show a box with the formulas in it.
public struct Graph: Codable, Hashable, Sendable {
    /// How many curves are drawn.
    public static let curveLimit = 6
    /// Far enough apart in lightness from a white and a dark canvas to be seen on both.
    public static let palette: [(name: String, color: RGBA)] = [
        ("Blue", RGBA(r: 0, g: 0.42, b: 0.85)), ("Red", RGBA(r: 0.82, g: 0.16, b: 0.14)),
        ("Green", RGBA(r: 0.11, g: 0.52, b: 0.24)), ("Purple", RGBA(r: 0.55, g: 0.28, b: 0.8)),
        ("Orange", RGBA(r: 0.8, g: 0.42, b: 0)), ("Teal", RGBA(r: 0, g: 0.5, b: 0.55)),
    ]
    /// Six formulas of the greatest length, with their line breaks.
    private static let longestText = curveLimit * (FormulaParser.longestText + 1)

    /// What to show across; `nil` is automatic.
    public var x: GraphSpan?
    /// What to show up and down; `nil` fits the curves.
    public var y: GraphSpan?
    /// The colors of the curves that do not have the usual one for their place.
    public var colors: [RGBA?]

    public init(x: GraphSpan? = nil, y: GraphSpan? = nil, colors: [RGBA?] = []) {
        (self.x, self.y, self.colors) = (x, y, colors)
    }

    /// Never fails: a graph that cannot be understood is one with nothing chosen.
    public init(from decoder: any Decoder) {
        let values = try? decoder.container(keyedBy: CodingKeys.self)
        x = try? values?.decode(GraphSpan.self, forKey: .x)
        y = try? values?.decode(GraphSpan.self, forKey: .y)
        colors = Array(((try? values?.decode([RGBA?].self, forKey: .colors)) ?? []).prefix(Self.curveLimit))
    }

    public func color(of curve: Int) -> RGBA {
        (colors.indices.contains(curve) ? colors[curve] : nil) ?? Self.palette[curve % Self.palette.count].color
    }

    /// The formulas in a text, however long that is.
    static func formulas(in text: String) -> [String] {
        // swiftlint:disable:next optional_data_string_conversion
        let start = String(decoding: text.utf8.prefix(longestText), as: UTF8.self)
        let lines = start.split(whereSeparator: \.isNewline).map { $0.trimmingCharacters(in: .whitespaces) }
        return Array(lines.filter { !$0.isEmpty }.prefix(curveLimit))
    }
}

public extension Shape {
    /// The graph it shows. A frame shows none, whatever a file says.
    var plot: Graph? { container == true ? nil : graph }

    /// The formulas of a graph.
    var formulas: [String] { Graph.formulas(in: text) }

    /// A graph on a white card.
    init(_ graph: Graph, of formulas: [String], in frame: Rect) {
        self.init(
            kind: .rectangle, frame: frame, fill: .white, stroke: .gray, lineWidth: 1,
            text: formulas.joined(separator: "\n"), textStyle: TextStyle(size: 13, alignment: .center))
        self.graph = graph
    }
}

public extension Item {
    /// The shape that shows a graph.
    var plot: Shape? {
        guard case .shape(let shape) = content, shape.plot != nil else { return nil }
        return shape
    }
}
