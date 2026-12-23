import Foundation

/// Works out a written sum such as `12 + 3*4 =`, in decimal so that `0.1 + 0.2` is `0.3`.
public enum Arithmetic {
    /// Longer text is not a sum someone wrote; this also bounds the work done.
    private static let longestText = 1_000

    /// The value of `text`, with an optional trailing `=`, using `+ - * / × ÷ ^`, parentheses and decimals.
    ///
    /// `nil` when the text is anything else, divides by zero, reaches 10³⁸ or is nested too deeply.
    public static func answer(for text: String) -> String? {
        guard text.utf8.count <= longestText else { return nil }
        var body = Substring(text.trimmingCharacters(in: .whitespacesAndNewlines))
        if body.last == "=" { body.removeLast() }
        var parser = Parser(body)
        guard let value = parser.sum(), parser.isFinished else { return nil }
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
}

private extension Decimal {
    /// The nearest `Double`, for the magnitudes and fractional powers that need no exactness.
    var double: Double { Double(description) ?? .nan }
}

/// Recursive descent. Every method returns `nil` for text it cannot take or a value it cannot hold.
private struct Parser {
    private static let deepest = 64
    private static let limit = Decimal(sign: .plus, exponent: 38, significand: 1)
    private static let largestExponent = 1_000_000

    private var rest: Substring
    private var depth = 0

    init(_ text: Substring) {
        rest = text
    }

    var isFinished: Bool { rest.allSatisfy(\.isWhitespace) }

    /// The next character that is not a space, left unread.
    private mutating func peek() -> Character? {
        rest = rest.drop(while: \.isWhitespace)
        return rest.first
    }

    private mutating func take(_ accepted: Character...) -> Character? {
        guard let next = peek(), accepted.contains(next) else { return nil }
        rest.removeFirst()
        return next
    }

    private func checked(_ value: Decimal) -> Decimal? {
        !value.isNaN && abs(value) < Self.limit ? value : nil
    }

    mutating func sum() -> Decimal? {
        guard var total = product() else { return nil }
        while let sign = take("+", "-", "−") {
            guard let next = product(), let result = checked(sign == "+" ? total + next : total - next) else {
                return nil
            }
            total = result
        }
        return total
    }

    private mutating func product() -> Decimal? {
        guard var total = signed() else { return nil }
        while let sign = take("*", "×", "/", "÷") {
            guard let next = signed() else { return nil }
            let divides = sign == "/" || sign == "÷"
            if divides, next.isZero { return nil }
            guard let result = checked(divides ? total / next : total * next) else { return nil }
            total = result
        }
        return total
    }

    /// A unary minus binds more loosely than `^`, so `-2^2` is `-4`. All nesting passes through here.
    private mutating func signed() -> Decimal? {
        guard depth < Self.deepest else { return nil }
        depth += 1
        defer { depth -= 1 }
        if take("-", "−") != nil { return signed().map { -$0 } }
        return power()
    }

    /// Right associative: `2^3^2` is `2^9`.
    private mutating func power() -> Decimal? {
        guard let base = atom() else { return nil }
        guard take("^") != nil else { return base }
        guard let exponent = signed() else { return nil }
        return raise(base, to: exponent)
    }

    private func raise(_ base: Decimal, to exponent: Decimal) -> Decimal? {
        var exact = exponent
        var whole = Decimal()
        NSDecimalRound(&whole, &exact, 0, .plain)
        if whole != exponent {
            // Fractional powers have no exact decimal form.
            let result = pow(base.double, exponent.double)
            return abs(result) < 1e38 ? Decimal(result) : nil
        }
        guard abs(exponent) <= Decimal(Self.largestExponent) else { return nil }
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

    private mutating func atom() -> Decimal? {
        if take("(") != nil {
            guard let value = sum(), take(")") != nil else { return nil }
            return value
        }
        return number()
    }

    /// `12`, `1.5` or `.5`, in ASCII digits.
    private mutating func number() -> Decimal? {
        _ = peek()
        let literal = rest.prefix { $0 == "." || ($0.isASCII && $0.isNumber) }
        let parts = literal.split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count <= 2, parts.last?.isEmpty == false,
            let value = Decimal(string: String(literal), locale: Locale(identifier: "en_US_POSIX"))
        else { return nil }
        rest = rest[literal.endIndex...]
        return checked(value)
    }
}
