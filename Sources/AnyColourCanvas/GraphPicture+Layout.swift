import AnyColourCore
import CoreGraphics
import CoreText
import Foundation

private enum Layout {
    static let inset = 10.0
    static let gridWidth = 0.5
    static let axisWidth = 1.0
    static let curveWidth = 2.0
    /// The most of the height that the formulas may take.
    static let legendShare = 0.4
    static let mark = 18.0
    static let gap = 6.0
}

extension GraphPicture {
    init(_ key: GraphPicture.Key) {
        let area = CGRect(x: 0, y: 0, width: key.width, height: key.height).insetBy(dx: Layout.inset, dy: Layout.inset)
        var legend = Legend(key, width: area.width, height: key.height * Layout.legendShare)
        plot = CGRect(x: area.minX, y: area.minY, width: area.width, height: max(1, area.height - legend.height))
        let made = GraphPlot(key.graph, of: key.formulas, width: plot.width, height: plot.height)
        scale = made.scale
        addAxes(key.style)
        for (i, lines) in made.curves.enumerated() {
            guard let lines else { continue }
            let path = CGMutablePath()
            for line in lines {
                path.addLines(between: line.map { CGPoint(x: plot.minX + $0.x, y: plot.minY + $0.y) })
                weight += line.count
            }
            curves.append(Line(path: path, color: key.graph.color(of: i), width: Layout.curveWidth))
        }
        legend.place(at: CGPoint(x: plot.minX, y: plot.maxY))
        lines += legend.marks
        labels += legend.labels
    }

    private static func label(_ words: String, _ style: TextStyle, at place: CGPoint, _ anchor: TextStyle.Alignment)
        -> Label
    {
        let line = CTLineCreateWithAttributedString(BoardRenderer.attributed(words, style))
        return Label(
            words: words, style: style, place: place, anchor: anchor, line: line,
            width: CTLineGetTypographicBounds(line, nil, nil, nil))
    }

    // MARK: Axes

    private func x(_ value: Double) -> Double {
        plot.minX + (value - scale.x.from) / (scale.x.to - scale.x.from) * plot.width
    }
    private func y(_ value: Double) -> Double {
        plot.minY + (scale.y.to - value) / (scale.y.to - scale.y.from) * plot.height
    }

    /// The numbers across, as many as there is room for.
    private func ticksAcross(_ style: TextStyle) -> [(place: Double, label: Label)] {
        var gap = 4 * style.size
        while true {
            let ticks = GraphScale.ticks(on: scale.x, atMost: plot.width / gap)
            let labels = ticks.map { (x($0.value), Self.label($0.words, style, at: .zero, .center)) }
            let widest = (labels.map(\.1.width).max() ?? 0) + Layout.gap
            let apart = labels.count > 1 ? labels[1].0 - labels[0].0 : .infinity
            if widest <= apart || gap > plot.width { return labels }
            gap = max(gap * 1.5, widest)
        }
    }

    private mutating func addAxes(_ style: TextStyle) {
        let across = ticksAcross(style)
        let down = GraphScale.ticks(on: scale.y, atMost: plot.height / (2.5 * style.size))
            .map { (y($0.value), Self.label($0.words, style, at: .zero, .trailing)) }
        // Where zero is, or else at the edge nearest to it.
        let origin = CGPoint(x: min(max(x(0), plot.minX), plot.maxX), y: min(max(y(0), plot.minY), plot.maxY))
        let (grid, axes) = (CGMutablePath(), CGMutablePath())
        for (place, _) in across {
            grid.addLines(between: [CGPoint(x: place, y: plot.minY), CGPoint(x: place, y: plot.maxY)])
        }
        for (place, _) in down {
            grid.addLines(between: [CGPoint(x: plot.minX, y: place), CGPoint(x: plot.maxX, y: place)])
        }
        axes.addLines(between: [CGPoint(x: plot.minX, y: origin.y), CGPoint(x: plot.maxX, y: origin.y)])
        axes.addLines(between: [CGPoint(x: origin.x, y: plot.minY), CGPoint(x: origin.x, y: plot.maxY)])
        var (light, strong) = (style.color, style.color)
        (light.a, strong.a) = (light.a * 0.18, strong.a * 0.7)
        lines = [
            Line(path: grid, color: light, width: Layout.gridWidth),
            Line(path: axes, color: strong, width: Layout.axisWidth),
        ]
        number(across, down, from: origin, style)
    }

    /// Puts the numbers under the one axis and to the left of the other, or on the other side when there is no room.
    private mutating func number(
        _ across: [(place: Double, label: Label)], _ down: [(place: Double, label: Label)], from origin: CGPoint,
        _ style: TextStyle
    ) {
        let isAbove = origin.y + 1.4 * style.size > plot.maxY + Layout.inset
        let level = isAbove ? origin.y - 0.4 * style.size : origin.y + 1.1 * style.size
        let widest = down.map(\.label.width).max() ?? 0
        let isRight = origin.x - widest - 4 < 0
        let side = isRight ? origin.x + 4 : origin.x - 4
        func add(_ label: Label, _ place: CGPoint, _ anchor: TextStyle.Alignment) {
            var label = label
            (label.place, label.anchor) = (place, anchor)
            // Not half off the card.
            if label.box.minX >= 0, label.box.maxX <= plot.maxX + Layout.inset { labels.append(label) }
        }
        // One zero is enough for both axes, clear of where they cross.
        let meetsAtZero = abs(x(0) - origin.x) < 1 && abs(y(0) - origin.y) < 1
        for (place, label) in across where !meetsAtZero || abs(place - origin.x) > 1 {
            add(label, CGPoint(x: place, y: level), .center)
        }
        for (place, label) in down {
            let isOrigin = meetsAtZero && abs(place - origin.y) <= 1
            // Not over the numbers across at the edge.
            if !isOrigin, abs(place + 0.35 * style.size - level) < style.size, isRight || isAbove { continue }
            add(
                label, CGPoint(x: side, y: isOrigin ? level : place + 0.35 * style.size),
                isRight ? .leading : .trailing)
        }
    }

    // MARK: Formulas

    /// The formulas under the graph, each with a mark in the color of its curve.
    private struct Legend {
        private(set) var marks: [Line] = []
        private(set) var labels: [Label] = []
        private(set) var height = 0.0

        /// Words longer than this never fit.
        private static let longest = 200

        init(_ key: GraphPicture.Key, width: Double, height limit: Double) {
            let size = key.style.size
            let row = 1.5 * size
            var end = CGPoint.zero
            for (i, formula) in key.formulas.enumerated() {
                let isDrawn = (try? Equation(formula)) != nil
                let start = isDrawn ? Layout.mark + Layout.gap : 0
                let label = Self.label(formula, key.style, fitting: width - start)
                if end.x > 0, end.x + start + label.width > width { end = CGPoint(x: 0, y: end.y + row) }
                guard end.y + row <= limit else { break }
                height = end.y + row + Layout.gap
                let base = end.y + row + Layout.gap - 0.4 * size
                if isDrawn {
                    let path = CGMutablePath()
                    let level = base - 0.33 * size
                    path.addLines(between: [CGPoint(x: end.x, y: level), CGPoint(x: end.x + Layout.mark, y: level)])
                    marks.append(Line(path: path, color: key.graph.color(of: i), width: Layout.curveWidth + 1))
                }
                var placed = label
                placed.place = CGPoint(x: end.x + start, y: base)
                labels.append(placed)
                end.x += start + label.width + 3 * Layout.gap
            }
        }

        /// The formula, or as much of its beginning as there is room for.
        private static func label(_ formula: String, _ style: TextStyle, fitting width: Double) -> Label {
            let whole = GraphPicture.label(String(formula.prefix(longest)), style, at: .zero, .leading)
            guard whole.width > width || formula.count > longest else { return whole }
            let share = min(1, width / max(whole.width, 1))
            let count = max(1, Int(Double(whole.words.count) * share) - 2)
            return GraphPicture.label("\(whole.words.prefix(count))…", style, at: .zero, .leading)
        }

        mutating func place(at corner: CGPoint) {
            var shift = CGAffineTransform(translationX: corner.x, y: corner.y)
            for i in marks.indices { marks[i].path = marks[i].path.copy(using: &shift) ?? marks[i].path }
            for i in labels.indices { labels[i].place = labels[i].place.applying(shift) }
        }
    }
}
