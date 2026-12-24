import Foundation
import Testing

@testable import AnyColourCore

struct FormulaTests {
    private func value(_ text: String, _ x: Double) throws -> Double {
        var calculator = FormulaCalculator(try FormulaParser.formula(Substring(text), .formula))
        return calculator.value(x: x, y: .nan)
    }

    private func check(_ values: KeyValuePairs<String, Double>, x: Double) throws {
        for (text, expected) in values {
            let found = try value(text, x)
            #expect(abs(found - expected) < 1e-12, "\(text) at \(x) is \(found)")
        }
    }

    @Test func signsBindAsTheyDoInABook() throws {
        try check(
            [
                "-x^2": -9, "(-x)^2": 9, "-x²": -9, "2^-x": 0.125, "2x^2": 18, "2(x+1)(x-1)": 16, "(x+1)x": 12,
                "x(x+1)": 12, ".5x": 1.5, "x² + 2x − 1": 14, "x³ – 1": 26, "6 ÷ x × 2": 4, "6/x*2": 4, "2 · x ⋅ 2": 12,
                "--x": 3, "5": 5, "10 - x - 2": 5, "2 - -x": 5,
            ], x: 3)
        try check(["2^3^x": 512, "x⁻¹": 0.5, "x¹⁰": 1_024, "1/2x": 1, "1/(2x)": 0.25, "x^1/2": 1, "2^2x": 8], x: 2)
        try check(["x^(1/3)": -2, "x^(2/3)": 4, "-x": 8], x: -8)
        let e = M_E
        try check(["e^2x": e * e, "e^(2x)": e * e, "xe^x": e, "X + E": 1 + e, "2pix": 2 * .pi, "2πx": 2 * .pi], x: 1)
    }

    @Test func functionsTakeWhatIsMeantForThem() throws {
        let (sine, cosine) = (sin(1.0), cos(1.0))
        try check(
            [
                "2sin x": 2 * sine, "sin 2x": sin(2), "sin2x": sin(2), "sinx": sine, "Sin(X)": sine,
                "sin x/2": sine / 2,
                "sin(x)/x": sine, "sin x + 1": sine + 1, "sin -x": -sine, "sin x cos x": sine * cosine,
                "sin(x)cos(x)": sine * cosine, "sin^2 x + cos^2 x": 1, "sin sin x": sin(sine), "sinh(x)": sinh(1),
                "sec x": 1 / cosine, "csc x": 1 / sine, "cot(x)": cosine / sine, "xsin(x)": sine,
                "tan x": sine / cosine,
            ], x: 1)
        let square = sin(3.0) * sin(3)
        try check(
            ["sin x^2": sin(9), "sin(x)^2": square, "sin^2(x)": square, "sin²x": square, "sin(x)x": 3 * sin(3)], x: 3)
        try check(
            ["sin^-1(x)": .pi / 6, "sin⁻¹ x": .pi / 6, "arccos(x)": .pi / 3, "tan^-1(2x)": .pi / 4, "acos x": .pi / 3],
            x: 0.5)
        try check(
            [
                "log2(x)": 6, "log₂ x": 6, "log x": log10(64), "log10(x)": log10(64), "log₁₀(x)": log10(64),
                "log2x": log10(128), "ln(x)": log(64), "ln e^x": 64, "cbrt(x)": 4, "sqrt(x)": 8, "sqrt x + 1": 9,
                "√x+1": 9, "√4x": 128, "√(x+36)": 10, "exp(x/64)": M_E,
            ], x: 64)
        try check(
            [
                "|x|": 3, "2|x|": 6, "|x|²": 9, "|x||x-1|": 12, "||x|-5|": 2, "|2(|x|)|": 6, "|x+1|x": -6,
                "ln|x|": log(3), "abs(x)": 3, "sign(x)": -1, "exp -x": exp(3), "floor(x/2)": -2, "ceil(x/2)": -1,
                "round(x/2)": -2, "cosh x": cosh(3), "tanh x": tanh(-3), "atan(x)": atan(-3),
            ], x: -3)
    }

    @Test(arguments: [("1/x", 0), ("sqrt(x)", -1), ("ln x", 0), ("x^0.5", -1), ("exp(x)", 1_000), ("0/x", 0)])
    func thereIsNoValueWhereThereIsNone(text: String, x: Double) throws {
        #expect(try value(text, x).isNaN)
    }

    @Test(
        arguments: [
            ("", .unfinished), ("y =", .unfinished), ("2 +", .unfinished), ("sin", .unfinished), ("2^", .unfinished),
            ("(x + 1", .unclosed), ("|x + 1", .unclosedBars), ("x + 1)", .unexpected(")")), ("()", .unexpected(")")),
            ("x + * 2", .unexpected("*")), ("x # 2", .unexpected("#")), ("1,5x", .comma), ("mx + b", .unknown("mx")),
            ("sinn(x)", .unknown("n")), ("x2", .numberAfter), ("ln^-1(x)", .inverse), ("y > 2x", .comparison),
            ("y = x = 2", .severalEquals), ("x^2 + y^2", .noEquals), ("2 = 3", .noVariable), ("½x", .unexpected("½")),
        ] as [(String, FormulaProblem)])
    func whatIsWrongIsSaid(text: String, problem: FormulaProblem) {
        #expect(throws: problem) { try Equation(text) }
        #expect(!problem.message.isEmpty)
    }

    @Test func hostileTextIsTurnedDownAndNotFollowed() {
        for (text, problem) in [
            (String(repeating: "(", count: 400) + "x" + String(repeating: ")", count: 400), FormulaProblem.tooDeep),
            (String(repeating: "|", count: 900) + "x", .tooDeep), (String(repeating: "√", count: 300) + "x", .tooDeep),
            (String(repeating: "sin", count: 300) + "x", .tooDeep),
            (String(repeating: "-", count: 900) + "x", .tooDeep),
            (String(repeating: "x^", count: 400) + "x", .tooDeep), (String(repeating: "x+", count: 5_000), .tooLong),
            (String(repeating: "(", count: 1_000_000), .tooLong),
        ] {
            #expect(throws: problem) { try Equation(text) }
        }
        // Long, but there is nothing wrong with it.
        #expect(throws: Never.self) { try Equation(String(repeating: "x+", count: 400) + "1") }
    }

    @Test func anEquationIsAFunctionOfXWhenItCanBe() throws {
        for text in ["y = 2x + 1", "Y=2x+1", "f(x) = 2x+1", "2x + 1 = y", "2x + 1"] {
            #expect(try Equation(text) == Equation("2x+1"), "\(text)")
        }
        for text in ["x^2 + y^2 = 9", "x = 2", "y = y^2", "y = 2 - xy"] {
            #expect(try !Equation(text).isFunction, "\(text)")
        }
    }
}
