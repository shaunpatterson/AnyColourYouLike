import AnyColourFuzzing
import Foundation

/// Makes a failing case smaller while it goes on failing in the same way.
///
/// Works inside the process that runs the cases, as starting one takes longer than most cases do. When a smaller case
/// ends the process, whoever started it goes on from there in another.
@MainActor
struct Shrinker {
    private static let longestPiece = 8

    let target: FuzzTarget
    let signature: String
    /// Cases that ended the process in some other way.
    let forbidden: Set<[Int]>
    let end: ContinuousClock.Instant
    private(set) var best: [Int]
    /// What could be left out, in numbers from the start.
    private var parts: [Range<Int>]

    /// `cases` holds the failing case, the bounds of its parts, and then the forbidden ones.
    init(_ target: FuzzTarget, _ signature: String, _ cases: [[Int]], seconds: Double) {
        (self.target, self.signature, end) = (target, signature, .now + .seconds(seconds))
        best = cases.first ?? []
        let bounds = cases.dropFirst().first ?? []
        parts = stride(from: 0, to: bounds.count - 1, by: 2).map { bounds[$0]..<bounds[$0 + 1] }
        forbidden = Set(cases.dropFirst(2))
    }

    private var hasTime: Bool { ContinuousClock.now < end }

    mutating func shrink() async {
        var before: [Int] = []
        while best != before, hasTime {
            before = best
            await removeParts()
            var size = Self.longestPiece
            while size > 0 {
                await sweep(step: size) { numbers, at in
                    [Array(numbers[..<at] + numbers.dropFirst(at + size)), Self.zeroed(numbers, at..<at + size)]
                }
                size /= 2
            }
            await sweep(step: 1) { numbers, at in
                [numbers[at] / 2, numbers[at] - 1].filter { $0 > 0 }.map { smaller in
                    var next = numbers
                    next[at] = smaller
                    return next
                }
            }
        }
    }

    private static func zeroed(_ numbers: [Int], _ range: Range<Int>) -> [Int] {
        var next = numbers
        for i in range.clamped(to: numbers.indices) { next[i] = 0 }
        return next
    }

    /// Leaves out whole parts of the case, largest first.
    private mutating func removeParts() async {
        var isSmaller = true
        while isSmaller, hasTime {
            isSmaller = false
            for part in parts.sorted(by: { $0.count > $1.count })
            where !part.isEmpty && part.upperBound <= best.count && hasTime {
                let next = Array(best[..<part.lowerBound] + best[part.upperBound...])
                isSmaller = await adopt(next)
                if isSmaller { break }
            }
        }
    }

    /// Tries changes at each place, going on from every one that still fails.
    private mutating func sweep(step: Int, _ ways: ([Int], Int) -> [[Int]]) async {
        var at = 0
        while at < best.count, hasTime {
            var isSmaller = false
            for way in ways(best, at) where way != best && !isSmaller { isSmaller = await adopt(way) }
            if !isSmaller { at += step }
        }
    }

    /// Takes `numbers` for the best case so far if they still fail.
    private mutating func adopt(_ numbers: [Int]) async -> Bool {
        guard !forbidden.contains(numbers) else { return false }
        Guard.say("? " + numbers.map(String.init).joined(separator: " "))
        let choices = Choices(replaying: numbers)
        var (open, found): ([Int], [Range<Int>]) = ([], [])
        choices.onPart = { begins, at in
            if begins { open.append(at) } else if let start = open.popLast() { found.append(start..<at) }
        }
        guard let complaint = await Worker.complaint(target, choices), Failure.signature(of: complaint) == signature
        else { return false }
        (best, parts) = (choices.made, found)
        Guard.say("* " + best.map(String.init).joined(separator: " "))
        return true
    }
}

/// Runs shrinkers one after another until a case gets no smaller.
enum Shrinking {
    private static let patience = 60.0

    static func shrink(_ target: String, _ signature: String, _ drawn: Child.Outcome) async throws -> [Int] {
        let end = ContinuousClock.now + .seconds(patience)
        var (best, parts) = (drawn.numbers, drawn.parts)
        var forbidden: [[Int]] = []
        while ContinuousClock.now < end {
            let bounds = parts.flatMap { [$0.lowerBound, $0.upperBound] }
            let left = (end - .now) / .seconds(1)
            let outcome = try await withFile([best, bounds] + forbidden) {
                try await Child.run(["shrink", target, $0, "\(left)", signature])
            }
            best = outcome.best ?? best
            guard let fatal = outcome.fatal else { return best }
            forbidden.append(outcome.tried)
            guard fatal.signature == signature else { continue }
            // Running it again tells where the parts are now, and which of the numbers it still uses.
            let again = try await withFile([outcome.tried]) { try await Child.run(["draw", target, $0]) }
            if again.numbers != best { (best, parts) = (again.numbers, again.parts) }
        }
        return best
    }

    private static func withFile<T>(_ cases: [[Int]], _ body: (String) async throws -> T) async throws -> T {
        let file = FileManager.default.temporaryDirectory.appending(path: "fuzz-case-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: file) }
        try Worker.write(cases, to: file)
        return try await body(file.path)
    }
}
