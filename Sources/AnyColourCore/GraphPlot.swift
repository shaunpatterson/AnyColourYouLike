/// Everything about a graph that depends on its formulas: what part of the plane it shows, and the lines of its curves.
package struct GraphPlot {
    package let scale: GraphScale
    /// For each formula, its lines in an area with the corner at the origin; `nil` for what is not a formula.
    package let curves: [[[Point]]?]

    /// `width` and `height` are of the area that the curves are drawn in, in points.
    package init(_ graph: Graph, of formulas: [String], width: Double, height: Double) {
        let equations = formulas.prefix(Graph.curveLimit).map { try? Equation($0) }
        scale = GraphScale(graph, equations.compactMap(\.self), width: width, height: height)
        let tracer = CurveTracer(scale: scale, width: width, height: height)
        curves = equations.map { $0.map(tracer.lines) }
    }
}
