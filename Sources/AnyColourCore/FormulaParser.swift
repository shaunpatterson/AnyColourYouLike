import Foundation

/// Reads sums and formulas. Recursive descent: every method reads one thing and adds the steps that work it out.
struct FormulaParser {
    /// What may be written.
    enum Dialect {
        /// Numbers and signs, as in `12 × 4`.
        case sum
        /// Also `x`, `y`, functions, `|x|`, and `2x` for `2 × x`.
        case formula
    }

    /// Longer text is not something someone wrote; this also bounds the work done.
    static let longestText = 1_000
    private static let deepest = 64
    private static let superscripts: [Character: Character] = [
        "⁰": "0", "¹": "1", "²": "2", "³": "3", "⁴": "4", "⁵": "5", "⁶": "6", "⁷": "7", "⁸": "8", "⁹": "9",
    ]

    private let dialect: Dialect
    private var formula = Formula()
    private var rest: Substring
    private var depth = 0
    /// Whether the next `|` ends something rather than beginning it.
    private var isInBars = false

    static func formula(_ text: Substring, _ dialect: Dialect) throws(FormulaProblem) -> Formula {
        guard text.utf8.count <= longestText else { throw .tooLong }
        var parser = Self(dialect: dialect, rest: text)
        try parser.sum()
        if parser.peek() != nil { throw parser.surprise }
        return parser.formula
    }

    private init(dialect: Dialect, rest: Substring) { (self.dialect, self.rest) = (dialect, rest) }

    // MARK: Reading characters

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

    private mutating func takeMinus() -> Bool { take("-", "−", "–") != nil }

    /// What is wrong when the next character cannot go on from what came before.
    private var surprise: FormulaProblem {
        guard let next = rest.first(where: { !$0.isWhitespace }) else { return .unfinished }
        if next == "," { return .comma }
        if next.isNumber, next.isASCII { return .numberAfter }
        if next.isLetter { return .unknown(String(rest.drop(while: \.isWhitespace).prefix(while: \.isLetter))) }
        return .unexpected(next)
    }

    /// All nesting passes through here.
    private mutating func nested(_ body: (inout Self) throws(FormulaProblem) -> Void) throws(FormulaProblem) {
        guard depth < Self.deepest else { throw .tooDeep }
        depth += 1
        try body(&self)
        depth -= 1
    }

    // MARK: Signs

    private mutating func sum() throws(FormulaProblem) {
        try product()
        while let sign = take("+", "-", "−", "–") {
            try product()
            formula.steps.append(sign == "+" ? .add : .subtract)
        }
    }

    private mutating func product() throws(FormulaProblem) {
        try signed()
        while true {
            if let sign = take("*", "×", "·", "⋅", "/", "÷") {
                try signed()
                formula.steps.append(sign == "/" || sign == "÷" ? .divide : .multiply)
            } else if startsFactor() {
                try power()
                formula.steps.append(.multiply)
            } else {
                return
            }
        }
    }

    /// Whether something follows that is multiplied without a sign, as the `x` of `2x` is.
    private mutating func startsFactor() -> Bool {
        guard dialect == .formula, let next = peek() else { return false }
        return next.isLetter || next == "(" || next == "√" || next == "|" && !isInBars
    }

    /// A unary minus binds more loosely than `^`, so `-2^2` is `-4`.
    private mutating func signed() throws(FormulaProblem) {
        try nested { parser throws(FormulaProblem) in
            if parser.takeMinus() {
                try parser.signed()
                parser.formula.steps.append(.negate)
            } else {
                try parser.power()
            }
        }
    }

    /// Right associative: `2^3^2` is `2^9`.
    private mutating func power() throws(FormulaProblem) {
        try atom()
        if let exponent = try superscript() {
            append(exponent)
        } else if take("^") != nil {
            try signed()
        } else {
            return
        }
        formula.steps.append(.power)
    }

    /// `²`, `⁻¹` and so on.
    private mutating func superscript() throws(FormulaProblem) -> Decimal? {
        guard let next = peek(), next == "⁻" || Self.superscripts[next] != nil else { return nil }
        if next == "⁻" { rest.removeFirst() }
        let digits = rest.prefix { Self.superscripts[$0] != nil }
        guard let size = Self.decimal(String(digits.compactMap { Self.superscripts[$0] })) else { throw surprise }
        rest = rest[digits.endIndex...]
        return next == "⁻" ? -size : size
    }

    // MARK: Values

    private mutating func atom() throws(FormulaProblem) {
        if take("(") != nil {
            let outer = isInBars
            isInBars = false
            try sum()
            isInBars = outer
            if take(")") == nil { throw peek() == nil ? .unclosed : surprise }
        } else if dialect == .formula, take("|") != nil {
            let outer = isInBars
            isInBars = true
            try sum()
            isInBars = outer
            if take("|") == nil { throw peek() == nil ? .unclosedBars : surprise }
            formula.steps.append(.call(.abs))
        } else if dialect == .formula, take("√") != nil {
            try nested { parser throws(FormulaProblem) in try parser.power() }
            formula.steps.append(.call(.sqrt))
        } else if dialect == .formula, peek()?.isLetter == true {
            try name()
        } else {
            append(try number())
        }
    }

    private mutating func append(_ value: Decimal) { formula.steps.append(.number(value, value.double)) }

    /// `12`, `1.5` or `.5`, in ASCII digits.
    private mutating func number() throws(FormulaProblem) -> Decimal {
        _ = peek()
        let literal = rest.prefix { $0 == "." || ($0.isASCII && $0.isNumber) }
        let parts = literal.split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count <= 2, parts.last?.isEmpty == false, let value = Self.decimal(String(literal)) else {
            if !literal.isEmpty { rest = rest[literal.endIndex...] }
            throw surprise
        }
        rest = rest[literal.endIndex...]
        return value
    }

    private static func decimal(_ digits: String) -> Decimal? {
        guard let value = Decimal(string: digits, locale: Locale(identifier: "en_US_POSIX")), !value.isNaN
        else { return nil }
        return value
    }

    // MARK: Names

    /// `x`, `y`, `pi`, `e` or a function. Names may touch: `2pix` is `2 × π × x`.
    private mutating func name() throws(FormulaProblem) {
        if let function = function() {
            rest = rest.dropFirst(function.length)
            try apply(function.function)
            return
        }
        let constants: [(String, Formula.Step)] = [
            ("pi", .number(.pi, .pi)), ("π", .number(.pi, .pi)), ("x", .x), ("y", .y),
            ("e", .number(Decimal(M_E), M_E)),
        ]
        guard let (name, step) = constants.first(where: { starts(with: $0.0) }) else { throw surprise }
        rest = rest.dropFirst(name.count)
        formula.steps.append(step)
    }

    /// Whichever way it is capitalized, because an iPad begins a line with a capital.
    private func starts(with name: String) -> Bool { rest.prefix(name.count).lowercased() == name }

    private func function() -> (function: MathFunction, length: Int)? {
        guard let (name, function) = MathFunction.names.first(where: { starts(with: $0.name) }) else { return nil }
        guard name == "log" else { return (function, name.count) }
        // Without the parenthesis, "log2x" is the logarithm of 2x.
        for (base, logarithm) in [("2(", MathFunction.log2), ("10(", .log)] where starts(with: name + base) {
            return (logarithm, name.count + base.count - 1)
        }
        for (base, logarithm) in [("₂", MathFunction.log2), ("₁₀", .log)] where starts(with: name + base) {
            return (logarithm, name.count + base.count)
        }
        return (function, name.count)
    }

    /// `sin(x)`, `sin x`, `sin²x`, `sin^2(x)` and `sin⁻¹(x)`.
    private mutating func apply(_ named: MathFunction) throws(FormulaProblem) {
        var (function, exponent) = (named, try superscript())
        if exponent == nil, take("^") != nil {
            let isNegative = takeMinus()
            let size = try number()
            exponent = isNegative ? -size : size
        }
        if exponent == -1 {
            guard let inverse = function.inverse else { throw .inverse }
            (function, exponent) = (inverse, nil)
        }
        try nested { parser throws(FormulaProblem) in try parser.argument() }
        formula.steps.append(.call(function))
        if let exponent {
            append(exponent)
            formula.steps.append(.power)
        }
    }

    /// What is in the parentheses; without any, all that is multiplied without a sign, up to the next function:
    /// `sin 2x cos x` is `sin(2x) × cos(x)`.
    private mutating func argument() throws(FormulaProblem) {
        if let next = peek(), next == "(" || next == "|" && !isInBars {
            try atom()
            return
        }
        let isNegative = takeMinus()
        try power()
        while startsFactor(), function() == nil {
            try power()
            formula.steps.append(.multiply)
        }
        if isNegative { formula.steps.append(.negate) }
    }
}

extension Decimal {
    /// The nearest `Double`, for the magnitudes and fractional powers that need no exactness.
    var double: Double { Double(description) ?? .nan }
}
