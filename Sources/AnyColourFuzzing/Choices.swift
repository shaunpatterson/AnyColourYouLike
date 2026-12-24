import Foundation

/// Where every random decision of a case comes from. A case is nothing but the list of numbers it drew, so it can be
/// played again from its seed, and made smaller by taking numbers out of the list.
///
/// Zero always has to be the plainest choice: a list that runs out goes on as zeros.
@MainActor
public final class Choices {
    private var state: UInt64
    private let recorded: [Int]?
    /// The numbers drawn so far.
    public private(set) var made: [Int] = []
    /// Told of every number before it is used, so that the list survives a crash.
    public var onDraw: ((Int) -> Void)?
    /// Told what the case does, in words, by somebody looking into it.
    public var onNote: ((String) -> Void)?

    public init(seed: UInt64) { (state, recorded) = (seed, nil) }

    public init(replaying numbers: [Int]) { (state, recorded) = (0, numbers) }

    /// Told where parts of the case that could be left out begin and end, in numbers drawn.
    public var onPart: ((_ begins: Bool, _ at: Int) -> Void)?

    /// Does something over and over, each time drawing first whether to go on. That way each round can be taken out
    /// of the list of numbers without the others becoming something else.
    @discardableResult
    func several<T>(upTo limit: Int, _ body: (Int) throws -> T) rethrows -> [T] {
        var results: [T] = []
        while results.count < limit, let one = try oneMore(of: limit, { try body(results.count) }) {
            results.append(one)
        }
        return results
    }

    func several(upTo limit: Int, _ body: () async throws -> Void) async rethrows {
        var count = 0
        while count < limit {
            onPart?(true, self.made.count)
            defer { onPart?(false, self.made.count) }
            guard goesOn(of: limit) else { return }
            try await body()
            count += 1
        }
    }

    private func oneMore<T>(of limit: Int, _ body: () throws -> T) rethrows -> T? {
        onPart?(true, made.count)
        defer { onPart?(false, made.count) }
        return goesOn(of: limit) ? try body() : nil
    }

    /// Stops half way on average.
    private func goesOn(of limit: Int) -> Bool { below(limit / 2 + 2) > 0 }

    func note(_ line: @autoclosure () -> String) { onNote?(line()) }

    /// A number from zero up to, but not including, `bound`.
    func below(_ bound: Int) -> Int {
        guard bound > 1 else { return 0 }
        let value: Int
        if let recorded {
            value = made.count < recorded.count ? min(max(recorded[made.count], 0), bound - 1) : 0
        } else {
            value = Int(truncatingIfNeeded: next() % UInt64(bound))
        }
        made.append(value)
        onDraw?(value)
        return value
    }

    /// SplitMix64.
    private func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }

    /// `true` once in `odds` times.
    func once(in odds: Int) -> Bool { below(odds) == odds - 1 }

    func pick<T>(_ options: [T]) -> T { options[below(options.count)] }

    func pick<T: CaseIterable>(_: T.Type) -> T { pick(Array(T.allCases)) }

    func maybe<T>(_ value: () -> T) -> T? { below(2) == 1 ? value() : nil }

    /// A number in `range`, in thousandths of its length.
    func number(_ range: ClosedRange<Double>) -> Double {
        range.lowerBound + Double(below(1_001)) / 1_000 * (range.upperBound - range.lowerBound)
    }

    func uuid() -> UUID {
        // Two draws give identifiers enough that never meet by chance, and the count keeps those of a case that was
        // shrunk to nothing but zeros apart.
        let (a, b) = (UInt32(below(1 << 31)), UInt32(below(1 << 31)))
        let count = UInt32(made.count)
        func byte(_ word: UInt32, _ n: UInt32) -> UInt8 { UInt8(truncatingIfNeeded: word >> (8 * n)) }
        return UUID(
            uuid: (
                byte(a, 0), byte(a, 1), byte(a, 2), byte(a, 3), byte(count, 0), byte(count, 1), 0x40, 0, 0x80, 0, 0, 0,
                byte(b, 0), byte(b, 1),
                byte(b, 2), byte(b, 3)
            ))
    }

    /// Words with a share of the characters that programs trip over.
    func words() -> String {
        let pieces = [
            "word ", "a", "\n", "two words", "é", "e\u{301}", "👩‍👩‍👧‍👦", "日本語", "العربية", "\u{200B}", "\t", "\r\n",
            "| & < \" '", "https://example.com/a?b=c", "\u{1}", "🇬🇧🇬", "\u{FFFD}", "1. ",
            "A long line of ordinary words ",
        ]
        return several(upTo: 8) { _ in pick(pieces) }.joined()
    }
}

/// Something that must always hold did not.
public struct Broken: Error, CustomStringConvertible {
    public let description: String

    init(_ description: String) { self.description = description }
}

func require(_ holds: Bool, _ message: @autoclosure () -> String) throws {
    if !holds { throw Broken(message()) }
}
