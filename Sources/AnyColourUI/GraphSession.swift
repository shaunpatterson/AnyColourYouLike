import AnyColourCanvas
import AnyColourCore
import Foundation
import Observation

/// The formulas and axes of a graph while somebody types them.
@MainActor
@Observable
final class GraphSession {
    struct Row: Identifiable {
        let id = UUID()
        var text: String
        var color: RGBA

        var isBlank: Bool { text.allSatisfy(\.isWhitespace) }

        /// Why it cannot be drawn; `nil` when it can, and while nothing is there.
        var problem: String? {
            if isBlank { return nil }
            do {
                _ = try Equation(text)
                return nil
            } catch {
                return error.message
            }
        }
    }

    /// One axis, as it is typed.
    struct Axis {
        var isAutomatic: Bool
        var from: String
        var to: String

        init(_ span: GraphSpan?) {
            isAutomatic = span == nil
            (from, to) = Self.words(span)
        }

        private static func words(_ span: GraphSpan?) -> (String, String) {
            func words(_ value: Double?) -> String { value.map { GraphScale.words(for: $0, digits: 12) } ?? "" }
            return (words(span?.from), words(span?.to))
        }

        /// What was typed; `nil` when that makes no sense.
        private var typed: GraphSpan? {
            guard let start = GraphScale.number(from), let end = GraphScale.number(to) else { return nil }
            return GraphSpan(start, end)
        }

        var span: GraphSpan? { isAutomatic ? nil : typed }

        var problem: String? {
            if isAutomatic || typed != nil { return nil }
            guard let start = GraphScale.number(from), let end = GraphScale.number(to) else {
                return "Type a number on each side, such as -10 or 2pi."
            }
            return start < end
                ? "Those numbers are too large or too close together."
                : "The first number has to be smaller than the second."
        }

        mutating func setAutomatic(_ on: Bool, showing span: GraphSpan?) {
            isAutomatic = on
            // What is shown now is the best place to begin.
            if !on { (from, to) = Self.words(span) }
        }
    }

    let request: GraphRequest
    var rows: [Row]
    var x: Axis
    var y: Axis

    init(_ request: GraphRequest) {
        self.request = request
        let known = request.shape.graph ?? Graph()
        let texts = request.shape.formulas
        rows = (texts.isEmpty ? [""] : texts).enumerated().map { Row(text: $1, color: known.color(of: $0)) }
        (x, y) = (Axis(known.x), Axis(known.y))
    }

    // MARK: Formulas

    var canAdd: Bool { rows.count < Graph.curveLimit }

    /// Returns the new row, to type in.
    func add() -> UUID? {
        guard canAdd else { return nil }
        let used = rows.map(\.color)
        let color = Graph.palette.map(\.color).first { !used.contains($0) } ?? Graph().color(of: rows.count)
        let row = Row(text: "", color: color)
        rows.append(row)
        return row.id
    }

    func remove(_ id: UUID) { if rows.count > 1 { rows.removeAll { $0.id == id } } }

    // MARK: What comes out

    private func graph(of rows: [Row]) -> Graph {
        let usual = Graph()
        let colors = rows.enumerated().map { $1.color == usual.color(of: $0) ? nil : $1.color }
        return Graph(x: x.span, y: y.span, colors: colors.allSatisfy { $0 == nil } ? [] : colors)
    }

    private static func formulas(_ rows: [Row]) -> [String] {
        rows.map { $0.text.split(whereSeparator: \.isNewline).joined(separator: " ") }
    }

    private var written: [Row] { rows.filter { !$0.isBlank } }

    var formulas: [String] { Self.formulas(written) }
    var graph: Graph { graph(of: written) }

    /// Whether everything typed makes sense.
    var isReady: Bool {
        !written.isEmpty && written.allSatisfy { $0.problem == nil } && x.problem == nil && y.problem == nil
    }

    /// The graph as it will look, without what cannot be drawn yet.
    var preview: Shape {
        let sound = written.filter { $0.problem == nil }
        var shape = request.shape
        shape.text = Self.formulas(sound).joined(separator: "\n")
        shape.graph = graph(of: sound)
        return shape
    }

    var scale: GraphScale? { BoardRenderer.graphScale(of: preview) }

    /// What the preview shows, in words.
    var summary: String {
        let shape = preview
        guard let words = BoardRenderer.graphScale(of: shape)?.words else { return "" }
        if !shape.text.isEmpty, BoardRenderer.isBlankGraph(shape) {
            return "There is nothing to see here: \(words)."
        }
        return "Shows \(words)."
    }
}
