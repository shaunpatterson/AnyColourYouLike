import Foundation

/// Works out a written sum such as `12 + 3*4 =`, in decimal so that `0.1 + 0.2` is `0.3`.
public enum Arithmetic {
    private static let limit = Decimal(sign: .plus, exponent: 38, significand: 1)
    private static let largestExponent = 1_000_000

    /// The value of `text`, with an optional trailing `=`, using `+ - * / × ÷ ^`, parentheses and decimals.
    ///
    /// `nil` when the text is anything else, divides by zero, reaches 10³⁸ or is nested too deeply.
    public static func answer(for text: String) -> String? {
        guard text.utf8.count <= FormulaParser.longestText else { return nil }
        var body = Substring(text.trimmingCharacters(in: .whitespacesAndNewlines))
        if body.last == "=" { body.removeLast() }
        guard let sum = try? FormulaParser.formula(body, .sum), let value = value(of: sum) else { return nil }
        return format(value)
    }

    /// At most 15 significant digits for fractions, so `1/3*3` reads as `1`; whole numbers stay exact.
    private static func format(_ value: Decimal) -> String {
        var exact = value
        var rounded = Decimal()
        NSDecimalRound(&rounded, &exact, 0, .plain)
        if rounded == value { return value.description }
        let magnitude = Int(log10(abs(value.double)).rounded(.down))
        NSDecimalRound(&rounded, &exact, 14 - magnitude, .plain)
        return rounded.description
    }

    private static func checked(_ value: Decimal) -> Decimal? {
        !value.isNaN && abs(value) < limit ? value : nil
    }

    /// `nil` as soon as something cannot be held, or there is no such number.
    private static func value(of sum: Formula) -> Decimal? {
        var stack: [Decimal] = []
        for step in sum.steps {
            guard let last = stack.popLast() else {
                guard case .number(let value, _) = step, let first = checked(value) else { return nil }
                stack.append(first)
                continue
            }
            switch step {
            case .number(let value, _):
                guard let next = checked(value) else { return nil }
                stack += [last, next]
            case .negate: stack.append(-last)
            default:
                guard let left = stack.popLast(), let result = join(left, last, by: step) else { return nil }
                stack.append(result)
            }
        }
        return stack.last
    }

    private static func join(_ left: Decimal, _ right: Decimal, by step: Formula.Step) -> Decimal? {
        switch step {
        case .add: checked(left + right)
        case .subtract: checked(left - right)
        case .multiply: checked(left * right)
        case .divide: right.isZero ? nil : checked(left / right)
        case .power: raise(left, to: right)
        default: nil
        }
    }

    private static func raise(_ base: Decimal, to exponent: Decimal) -> Decimal? {
        var exact = exponent
        var whole = Decimal()
        NSDecimalRound(&whole, &exact, 0, .plain)
        if whole != exponent {
            // Fractional powers have no exact decimal form.
            let result = pow(base.double, exponent.double)
            return abs(result) < 1e38 ? Decimal(result) : nil
        }
        guard abs(exponent) <= Decimal(largestExponent) else { return nil }
        if exponent < 0, base.isZero { return nil }
        var factor = exponent < 0 ? 1 / base : base
        guard var remaining = Int(abs(exponent).description) else { return nil }
        var result: Decimal = 1
        while remaining > 0 {
            if !remaining.isMultiple(of: 2) {
                guard let next = checked(result * factor) else { return nil }
                result = next
            }
            remaining /= 2
            if remaining > 0 {
                guard let square = checked(factor * factor) else { return nil }
                factor = square
            }
        }
        return result
    }
}
