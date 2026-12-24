import Foundation

/// The part of the plane that a graph shows, and the round numbers along its edges.
public struct GraphScale: Equatable, Sendable {
    public let x: GraphSpan
    public let y: GraphSpan

    private static let samples = 200
    /// A curve that goes this many times further than most of it does goes to infinity, or as good as.
    private static let runaway = 4.0

    init(x: GraphSpan, y: GraphSpan) { (self.x, self.y) = (x, y) }

    /// `width` and `height` are of the area that the curves are drawn in.
    init(_ graph: Graph, _ equations: [Equation], width: Double, height: Double) {
        x = graph.x ?? .usual
        if let chosen = graph.y {
            y = chosen
        } else if equations.isEmpty || equations.contains(where: { !$0.isFunction }) {
            // A circle should be round.
            let reach = x.size * min(max(height / width, 0.01), 100) / 2
            y = GraphSpan(fitting: -reach, reach) ?? .usual
        } else {
            y = Self.fitted(equations, over: x)
        }
    }

    // MARK: Fitting the curves

    private static func fitted(_ equations: [Equation], over x: GraphSpan) -> GraphSpan {
        var values: [Double] = []
        for case .function(let formula) in equations.map(\.form) {
            var calculator = FormulaCalculator(formula)
            let step = x.size / Double(samples)
            values += (0...samples).map { calculator.value(x: x.from + Double($0) * step, y: .nan) }.filter {
                !$0.isNaN
            }
        }
        values.sort()
        guard var low = values.first, var high = values.last else { return .usual }
        let most = (low: values[values.count / 20], high: values[values.count - 1 - values.count / 20])
        if high - low > runaway * (most.high - most.low), most.high > most.low {
            let (middle, reach) = ((most.low + most.high) / 2, most.high - most.low)
            (low, high) = (max(low, middle - reach), min(high, middle + reach))
        }
        // The axis is worth showing when it is near.
        if low > 0, low <= high / 2 || low == high { low = 0 }
        if high < 0, high >= low / 2 || low == high { high = 0 }
        let room = high > low ? (high - low) / 20 : max(high.magnitude / 2, 1)
        // Up to round numbers, so that the highest line of the grid is the edge.
        let line = step(over: high - low + 2 * room, atMost: 8)
        let bottom = low == 0 ? 0 : ((low - room) / line).rounded(.down) * line
        let top = high == 0 ? 0 : ((high + room) / line).rounded(.up) * line
        return GraphSpan(fitting: bottom, top) ?? .usual
    }

    // MARK: Numbers along an axis

    /// 1, 2 or 5 with zeros: the smallest that goes into `size` no more than `count` times.
    static func step(over size: Double, atMost count: Double) -> Double {
        let least = size / max(count, 1)
        let power = pow(10, log10(least).rounded(.down))
        guard power.isFinite, power > 0 else { return 1 }
        return ([1, 2, 5, 10].first { $0 * power >= least * (1 - 1e-9) } ?? 10) * power
    }

    /// The round numbers on an axis.
    package static func ticks(on span: GraphSpan, atMost count: Double) -> [(value: Double, words: String)] {
        let step = step(over: span.size, atMost: min(max(count, 1), 40))
        let first = (span.from / step - 1e-6).rounded(.up)
        let number = Int(((span.to / step + 1e-6).rounded(.down) - first).clamped(to: -1...50))
        return (0..<max(0, number + 1)).map { i in
            let value = (first + Double(i)) * step
            return (value, words(for: value, step: step, largest: max(span.from.magnitude, span.to.magnitude)))
        }
    }

    private static func words(for value: Double, step: Double, largest: Double) -> String {
        if value.magnitude < step / 2 { return "0" }
        let digits = log10(step).rounded(.down)
        if largest >= 1e6 || digits < -4 {
            // The same power for all of them, so that they can be compared.
            let size = log10(largest * (1 + 1e-9)).rounded(.down)
            let start = String(format: "%.\(Int(max(0, size - digits)))f", value / pow(10, size))
            return sign("\(start)×10\(superscript(Int(size)))")
        }
        return sign(String(format: "%.\(Int(max(0, -digits)))f", value))
    }

    private static func sign(_ number: String) -> String { number.replacing("-", with: "−") }

    private static func superscript(_ number: Int) -> String {
        let digits = Array("⁰¹²³⁴⁵⁶⁷⁸⁹")
        return (number < 0 ? "⁻" : "")
            + String(String(number.magnitude).compactMap(\.wholeNumberValue).map { digits[$0] })
    }

    // MARK: In words

    /// A number as it is typed and read out, with at least this many digits if it has them.
    public static func words(for value: Double, digits: Int = 4) -> String {
        guard value.isFinite, value != 0 else { return "0" }
        // Only what is behind the point is ever rounded.
        let scale = pow(10, max(0, Double(digits - 1) - log10(value.magnitude).rounded(.down)))
        let number = String(format: "%.9f", (value * scale).rounded() / scale)
        let end = number.lastIndex { $0 != "0" } ?? number.startIndex
        return sign(String(number[...end]).trimmingCharacters(in: CharacterSet(charactersIn: ".")))
    }

    /// The number somebody typed, which may be a sum: `-10`, `2pi` or `3/4`.
    public static func number(_ text: String) -> Double? {
        guard let sum = try? FormulaParser.formula(Substring(text), .formula), !sum.usesX, !sum.usesY else {
            return nil
        }
        var calculator = FormulaCalculator(sum)
        let value = calculator.value(x: .nan, y: .nan)
        return value.isNaN ? nil : value
    }

    /// "x from −10 to 10, y from 0 to 100".
    public var words: String {
        [("x", x), ("y", y)].map { name, span in
            "\(name) from \(Self.words(for: span.from)) to \(Self.words(for: span.to))"
        }
        .joined(separator: ", ")
    }
}
