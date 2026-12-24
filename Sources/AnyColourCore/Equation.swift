import Foundation

/// A formula that a curve can be drawn from.
public struct Equation: Equatable, Sendable {
    enum Form: Equatable, Sendable {
        /// `y = 2x + 1`: one height for each place across.
        case function(Formula)
        /// `x² + y² = 9`: wherever the left side less the right is zero.
        case relation(Formula)
    }

    /// `f(x)` is another way to say `y`.
    private static let namesOfY: Set = ["y", "f(x)", "g(x)", "h(x)"]
    private static let comparisons: Set<Character> = ["<", ">", "≤", "≥", "≠"]

    let form: Form

    /// `y = …`, `f(x) = …`, a formula by itself, or any equation in `x` and `y`.
    public init(_ text: String) throws(FormulaProblem) {
        guard text.utf8.count <= FormulaParser.longestText else { throw .tooLong }
        if text.contains(where: Self.comparisons.contains) { throw .comparison }
        let sides = text.split(separator: "=", maxSplits: 2, omittingEmptySubsequences: false)
        switch sides.count {
        case 1:
            let formula = try FormulaParser.formula(sides[0], .formula)
            if formula.usesY { throw .noEquals }
            form = .function(formula)
        case 2:
            let isY = sides.map { Self.namesOfY.contains($0.filter { !$0.isWhitespace }.lowercased()) }
            let formulas = try Self.read(sides, isY)
            if isY[0] || isY[1], !formulas[isY[0] ? 1 : 0].usesY {
                form = .function(formulas[isY[0] ? 1 : 0])
            } else {
                let difference = Formula(steps: formulas[0].steps + formulas[1].steps + [.subtract])
                guard difference.usesX || difference.usesY else { throw .noVariable }
                form = .relation(difference)
            }
        default: throw .severalEquals
        }
    }

    private static func read(_ sides: [Substring], _ isY: [Bool]) throws(FormulaProblem) -> [Formula] {
        var formulas: [Formula] = []
        for (side, isName) in zip(sides, isY) {
            formulas.append(isName ? Formula(steps: [.y]) : try FormulaParser.formula(side, .formula))
        }
        return formulas
    }

    var isFunction: Bool { if case .function = form { true } else { false } }
}
