import Testing

@testable import AnyColourCore

struct ArithmeticTests {
    @Test(arguments: [
        ("12 + 3*4 =", "24"),
        ("12+3*4", "24"),
        ("(12 + 3) * 4 =", "60"),
        ("20 - 4 - 3", "13"),
        ("100 / 5 / 2", "10"),
        ("6 × 7", "42"),
        ("9 ÷ 2 =", "4.5"),
        ("7 − 10", "-3"),
        ("2^3^2", "512"),
        ("2*3^2", "18"),
        ("-2^2", "-4"),
        ("(-2)^2", "4"),
        ("2^-2", "0.25"),
        ("9^0.5", "3"),
        ("-3 + 5", "2"),
        ("4 * -(1 + 1)", "-8"),
        ("--5", "5"),
        ("0.1 + 0.2 =", "0.3"),
        (".5 * 4", "2"),
        ("1/3*3", "1"),
        ("1/3", "0.333333333333333"),
        ("2/3", "0.666666666666667"),
        ("2^0.5", "1.4142135623731"),
        ("123456789 * 987654321", "121932631112635269"),
        ("0 * -1", "0"),
        ("  1 +\n2  =  ", "3"),
    ])
    func works(text: String, expected: String) {
        #expect(Arithmetic.answer(for: text) == expected)
    }

    @Test(arguments: [
        "", "=", "hello", "12 apples + 3", "1 + ", "+1", "1 2", "1 2 + 1", "2(3)", "(1+2", "1+2)", "()", "1..2",
        "5.", ".", "1.2.3", "1,000 + 1", "1 + 2 = 3", "1 + 2 ==", "2 x 3", "١ + ٢", "½ + 1",
    ])
    func rejectsWhatIsNotASum(text: String) {
        #expect(Arithmetic.answer(for: text) == nil)
    }

    @Test(arguments: ["1/0", "1 ÷ (2 - 2)", "0^-1", "5 / 0.0"])
    func rejectsDivisionByZero(text: String) {
        #expect(Arithmetic.answer(for: text) == nil)
    }

    @Test(arguments: [
        "10^38", "10^19 * 10^19", "9^9^9", "2^10000000000", "1000000000000000000000000000000000000000", "10^40.5",
        "1 / 10^-99", "(-8)^0.5", "0.1^200", "10^-100 * 10^-100",
    ])
    func rejectsValuesItCannotHold(text: String) {
        #expect(Arithmetic.answer(for: text) == nil)
    }

    @Test func rejectsDeepNestingInsteadOfOverflowingTheStack() {
        for text in [
            String(repeating: "(", count: 400) + "1" + String(repeating: ")", count: 400),
            String(repeating: "-", count: 900) + "1",
            String(repeating: "2^", count: 400) + "1",
            String(repeating: "(", count: 1_000_000),
        ] {
            #expect(Arithmetic.answer(for: text) == nil)
        }
        #expect(
            Arithmetic.answer(for: String(repeating: "(", count: 30) + "1" + String(repeating: ")", count: 30)) == "1")
    }
}
