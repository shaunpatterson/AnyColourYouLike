import AnyColourCanvas
import AnyColourCore
import Foundation

/// Formulas somebody types into a graph, and graphs from files.
@MainActor
enum GraphTarget {
    static func graph(_ choices: Choices, _ folder: URL) async throws {
        switch choices.below(4) {
        case 0: try worksOut(choices)
        case 1: try line(choices)
        case 2: try plot(choices)
        default: try await picture(choices, folder)
        }
    }

    // MARK: Values

    /// What a formula comes to, and how far off that may be: each step rounds, and later ones may make more of it.
    /// The sine of a large number is decided by its last digits.
    private struct Worth {
        var value: Double
        /// Infinite when rounding decides even whether there is a value.
        var slack = 0.0

        /// What a step makes of the slack of what goes in, and what it adds by itself.
        init(_ value: Double, slack: Double) {
            self.value = value
            let rounding = value == 0 || !value.isFinite ? 0 : 4 * value.ulp
            self.slack = slack.isNaN ? .infinity : slack + rounding
        }

        init(exactly value: Double) { self.value = value }

        static func + (a: Self, b: Self) -> Self { Self(a.value + b.value, slack: a.slack + b.slack) }
        static func - (a: Self, b: Self) -> Self { Self(a.value - b.value, slack: a.slack + b.slack) }

        static func * (a: Self, b: Self) -> Self {
            let off =
                (a.slack == 0 ? 0 : a.slack * abs(b.value)) + (b.slack == 0 ? 0 : b.slack * abs(a.value))
                + a.slack * b.slack
            return Self(a.value * b.value, slack: off)
        }

        static func / (a: Self, b: Self) -> Self {
            let ratio = a.value / b.value
            // Exactly nothing below the line is no value, and nearly nothing may be anything.
            if a.slack == 0, b.slack == 0 { return Self(ratio, slack: 0) }
            let least = abs(b.value) - b.slack
            return Self(ratio, slack: least > 0 ? (a.slack + abs(ratio) * b.slack) / least : .infinity)
        }

        var root: Self {
            if slack == 0 { return Self(value.squareRoot(), slack: 0) }
            // Below zero there is none.
            if abs(value) <= slack { return Self(value.squareRoot(), slack: .infinity) }
            return Self(value.squareRoot(), slack: value > 0 ? slack / value.squareRoot() : 0)
        }

        var sine: Self { Self(sin(value), slack: slack) }
        var size: Self { Self(abs(value), slack: slack) }
    }

    /// A formula and what it comes to, worked out while it is made up.
    private static func worksOut(_ choices: Choices) throws {
        let (text, worth) = formula(choices, depth: 1 + choices.below(5))
        let value = worth.value
        choices.note("\(text) is \(value), give or take \(worth.slack)")
        // Longer than a formula may be, or decided by rounding.
        guard text.utf8.count <= 1_000, worth.slack.isFinite else { return }
        let found = GraphScale.number(text)
        guard value.isFinite else {
            try require(found == nil, "“\(text)” has no value, but came to \(found ?? 0)")
            return
        }
        guard let found else { throw Broken("a formula was not understood: “\(text)”") }
        let limit = max(1e-9 * max(1, abs(value)), worth.slack)
        try require(abs(found - value) <= limit, "“\(text)” is \(value) and not \(found)")
        let words = GraphScale.words(for: value)
        guard (1e-6...1e12).contains(abs(value)) else { return }
        let again = GraphScale.number(words) ?? .nan
        try require(abs(again - value) <= 1e-3 * abs(value), "\(value) is written as “\(words)”")
    }

    private static func formula(_ choices: Choices, depth: Int) -> (String, Worth) {
        guard depth > 0 else {
            let (text, value) = choices.pick([
                ("1", 1), ("2", 2), ("0.5", 0.5), (".25", 0.25), ("pi", .pi), ("e", M_E), ("0", 0),
            ])
            return (text, Worth(exactly: value))
        }
        let (a, x) = formula(choices, depth: depth - 1)
        switch choices.below(9) {
        case 0: return ("sin(\(a))", x.sine)
        case 1: return ("√(\(a))", x.root)
        case 2: return ("|\(a)|", x.size)
        // A minus is weaker than a power.
        case 3: return ("(-(\(a))^2)", Worth(exactly: 0) - x * x)
        case 4: return ("2(\(a))", Worth(exactly: 2) * x)
        case 5: return ("(\(a))³", x * x * x)
        default:
            let (b, y) = formula(choices, depth: depth - 1)
            return choices.pick([
                ("(\(a)+\(b))", x + y), ("(\(a) − \(b))", x - y), ("(\(a))(\(b))", x * y), ("(\(a))/(\(b))", x / y),
                ("(1+\(a)×\(b))", Worth(exactly: 1) + x * y),
            ])
        }
    }

    // MARK: Curves

    /// A straight line has to go where the numbers say.
    private static func line(_ choices: Choices) throws {
        let (slope, start) = (Double(choices.below(9) - 4), Double(choices.below(9) - 4))
        let name = choices.pick(["y = ", "f(x)=", "", "Y="])
        let (graph, width, height) = (Graph(x: span(choices), y: span(choices)), 300.0, 200.0)
        let plot = GraphPlot(graph, of: ["\(name)(\(Int(slope)))x + (\(Int(start)))"], width: width, height: height)
        guard let lines = plot.curves.compactMap(\.self).first else { throw Broken("a line is no formula") }
        let (across, up) = (plot.scale.x, plot.scale.y)
        for p in lines.joined() {
            let x = across.from + p.x / width * (across.to - across.from)
            let y = up.to - p.y / height * (up.to - up.from)
            // How far beside the line that is, in points.
            let (rise, run) = (height / (up.to - up.from), width / (across.to - across.from))
            let away = abs(slope * x + start - y) * rise / hypot(1, slope * rise / run)
            try require(away < 0.05, "a line passes through \(x), \(y), \(away) points beside it")
        }
        let middle = slope * (across.from + across.to) / 2 + start
        let shows = middle >= up.from && middle <= up.to
        try require(!shows || !lines.isEmpty, "a line that crosses the graph is not drawn")
    }

    private static func plot(_ choices: Choices) throws {
        let formulas = choices.several(upTo: 8) { _ in typed(choices) }
        // From the least that is left of the smallest graph that is drawn.
        let size = (width: choices.pick([200.0, 20, 40, 3_000]), height: choices.pick([200.0, 1, 40, 3_000]))
        choices.note(formulas.joined(separator: "\n"))
        for formula in formulas {
            do { _ = try Equation(formula) } catch { try require(!error.message.isEmpty, "a problem without words") }
        }
        let graph = Graph(x: span(choices), y: span(choices))
        let plot = GraphPlot(graph, of: formulas, width: size.width, height: size.height)
        for line in plot.curves.compactMap(\.self).joined() {
            // A little beyond the edge, so that ends of lines are out of sight.
            let isInside = line.allSatisfy { p in
                p.x >= -0.01 && p.x <= size.width + 0.01 && p.y >= -4.01 && p.y <= size.height + 4.01
            }
            try require(isInside, "a curve leaves the graph")
            try require(line.count > 1, "a curve of one point")
        }
        for span in [plot.scale.x, plot.scale.y] {
            let ticks = GraphScale.ticks(on: span, atMost: choices.number(0...60))
            let isRising = zip(ticks, ticks.dropFirst()).allSatisfy { $0.value < $1.value }
            try require(isRising, "the numbers on an axis are out of order")
            try require(Set(ticks.map(\.words)).count == ticks.count, "two numbers on an axis look the same: \(span)")
        }
    }

    private static func typed(_ choices: Choices) -> String {
        let whole = ["x^2 + y^2 = 9", "y = tan(x)", "1/x", "sin(1000x)", "y = floor x", "x^x", "|x|+|y|=4", "x=2"]
        if choices.below(2) == 0 { return choices.pick(whole) }
        return choices.several(upTo: 24) { _ in choices.pick(pieces) }.joined()
    }

    private static let pieces = [
        "x", "y", "2", "0.5", "+", "-", "*", "/", "^", "(", ")", "|", "=", " ", "sin", "ln", "√", "²", "⁻¹", "pi", "e",
        "log₂", "log10(", ",", "9999999999", "((((((((((((", "é", "٣", "<",
    ]

    private static func span(_ choices: Choices) -> GraphSpan? {
        let places = [0.0, 1, -1, 10, 1e-9, 1e-3, 100_000, 100_001, 1e12, -1e12, 999_999_000, 1e9]
        return choices.below(2) == 0 ? nil : GraphSpan(choices.pick(places), choices.pick(places))
    }

    // MARK: Pictures

    private static func picture(_ choices: Choices, _ folder: URL) async throws {
        var frame = choices.rect()
        if choices.once(in: 4) { (frame.width, frame.height) = (choices.number(1...60), choices.number(1...3_000)) }
        let formulas = choices.several(upTo: 8) { _ in typed(choices) }
        var graph = Graph(x: span(choices), y: span(choices), colors: [nil, choices.color()])
        let bytes = try choices.damagedFile(JSONEncoder().encode(graph))
        choices.note("\(formulas) \(bytes.text)")
        if let read = KeptFile.read(Graph.self, from: bytes) { graph = read }
        var shape = Shape(graph, of: formulas, in: frame)
        shape.textStyle = choices.style()
        let board = Board(title: "", items: [Item(content: .shape(shape), rotation: choices.number(-3...3))])
        try Checks.canBeRead(board, "with a damaged graph")
        try await Checks.survivesSaving(board, choices, in: folder)
        _ = (BoardRenderer.graphScale(of: shape), BoardRenderer.isBlankGraph(shape))
        try require(FileTargets.drawn(board) != nil, "a graph cannot be drawn")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let file = folder.appending(path: "graph.svg")
        _ = try await BoardExport(board).svg(to: file, files: [:]) { _ in }
        try PageCheck.isXML(Data(contentsOf: file), "the SVG of a graph")
    }
}
