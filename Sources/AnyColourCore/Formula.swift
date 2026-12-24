import Foundation

/// What a sum or a formula works out, as steps that each take their values from a stack and leave one on it.
///
/// A list rather than a tree: however long the text is, neither working it out nor letting go of it can recurse.
struct Formula: Equatable, Sendable {
    enum Step: Equatable, Sendable {
        /// Exact for sums, and the nearest `Double` for curves.
        case number(Decimal, Double)
        case x, y
        case negate, add, subtract, multiply, divide, power
        case call(MathFunction)
    }

    var steps: [Step] = []

    var usesX: Bool { steps.contains(.x) }
    var usesY: Bool { steps.contains(.y) }
}

/// The functions that can be written by name.
enum MathFunction: Sendable {
    case sin, cos, tan, sec, csc, cot, asin, acos, atan, sinh, cosh, tanh
    case sqrt, cbrt, ln, log, log2, exp, abs, floor, ceil, round, sign

    /// Longest first, so that `sinh` is not read as `sin` of `h`.
    static let names: [(name: String, function: Self)] = [
        ("arcsin", .asin), ("arccos", .acos), ("arctan", .atan), ("floor", .floor), ("round", .round),
        ("asin", .asin), ("acos", .acos), ("atan", .atan), ("sinh", .sinh), ("cosh", .cosh), ("tanh", .tanh),
        ("sqrt", .sqrt), ("cbrt", .cbrt), ("ceil", .ceil), ("sign", .sign), ("sin", .sin), ("cos", .cos),
        ("tan", .tan), ("sec", .sec), ("csc", .csc), ("cot", .cot), ("log", .log), ("exp", .exp), ("abs", .abs),
        ("sgn", .sign), ("ctg", .cot), ("tg", .tan), ("lg", .log), ("ln", .ln),
    ]

    /// What `sin⁻¹` means, for the functions that have such a one.
    var inverse: Self? {
        switch self {
        case .sin: .asin
        case .cos: .acos
        case .tan: .atan
        default: nil
        }
    }

    // One line for each function.
    // swiftlint:disable:next cyclomatic_complexity
    func callAsFunction(_ v: Double) -> Double {
        switch self {
        case .sin: Foundation.sin(v)
        case .cos: Foundation.cos(v)
        case .tan: Foundation.tan(v)
        case .sec: 1 / Foundation.cos(v)
        case .csc: 1 / Foundation.sin(v)
        case .cot: 1 / Foundation.tan(v)
        case .asin: Foundation.asin(v)
        case .acos: Foundation.acos(v)
        case .atan: Foundation.atan(v)
        case .sinh: Foundation.sinh(v)
        case .cosh: Foundation.cosh(v)
        case .tanh: Foundation.tanh(v)
        case .sqrt: v.squareRoot()
        case .cbrt: Foundation.cbrt(v)
        case .ln: Foundation.log(v)
        case .log: log10(v)
        case .log2: Foundation.log2(v)
        case .exp: Foundation.exp(v)
        case .abs: v.magnitude
        case .floor: v.rounded(.down)
        case .ceil: v.rounded(.up)
        case .round: v.rounded()
        case .sign: v > 0 ? 1 : v < 0 ? -1 : v
        }
    }
}

/// Works a formula out for one point after another, in the same memory.
struct FormulaCalculator {
    private let steps: [Formula.Step]
    private var stack: [Double] = []

    init(_ formula: Formula) { steps = formula.steps }

    /// Not a number where the formula has no value.
    mutating func value(x: Double, y: Double) -> Double {
        stack.removeAll(keepingCapacity: true)
        for step in steps {
            switch step {
            case .number(_, let value): stack.append(value)
            case .x: stack.append(x)
            case .y: stack.append(y)
            case .negate: change { -$0 }
            case .call(let function): change { function($0) }
            case .add, .subtract, .multiply, .divide, .power: join(by: step)
            }
        }
        guard let result = stack.last, result.isFinite else { return .nan }
        return result
    }

    private mutating func change(_ body: (Double) -> Double) {
        guard let value = stack.popLast() else { return }
        stack.append(body(value))
    }

    private mutating func join(by step: Formula.Step) {
        guard let right = stack.popLast(), let left = stack.popLast() else { return }
        switch step {
        case .add: stack.append(left + right)
        case .subtract: stack.append(left - right)
        case .multiply: stack.append(left * right)
        case .divide: stack.append(left / right)
        default: stack.append(Self.power(left, right))
        }
    }

    /// A negative number has a cube root, though `1/3` is not quite a third.
    private static func power(_ base: Double, _ exponent: Double) -> Double {
        let result = pow(base, exponent)
        guard result.isNaN, base < 0, exponent.magnitude < 100 else { return result }
        for root in [3.0, 5, 7, 9] {
            let top = (exponent * root).rounded()
            guard (exponent * root - top).magnitude < 1e-12 else { continue }
            let size = pow(-base, exponent)
            return top.remainder(dividingBy: 2) == 0 ? size : -size
        }
        return result
    }
}
