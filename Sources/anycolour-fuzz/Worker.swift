import AnyColourFuzzing
import Foundation

/// Runs cases in this process, saying what it is doing in lines the campaign understands:
///
///     > 12              case 12 begins
///     = 12              and held up
///     ! 12 complaint    or did not
@MainActor
struct Worker {
    private static let memoryLimit = 1_500.0

    private let target: FuzzTarget

    init(_ target: FuzzTarget) {
        self.target = target
        Guard.start()
    }

    func run(from first: UInt64, count: Int, seconds: Double) async {
        let end = ContinuousClock.now + .seconds(seconds)
        for i in 0..<UInt64(count) where ContinuousClock.now < end {
            _ = await run(first + i, Choices(seed: first + i))
            // Lets go of what the system's frameworks have left to be released.
            await Task.yield()
            // What they keep for good adds up as well, so a new process takes over.
            if Guard.footprint > Self.memoryLimit { return }
        }
    }

    /// Goes on from the case in a file, with a line `? 1 2 3` for each it tries and `* 1 2 3` for each that still
    /// fails.
    func shrink(_ file: String, _ signature: String, seconds: Double) async {
        var shrinker = Shrinker(target, signature, Self.read(URL(filePath: file)), seconds: seconds)
        await shrinker.shrink()
        // It ended by itself, not in the middle of a case.
        Guard.say("= 0")
    }

    /// Prints every number a case draws as it draws it, and `( 12` and `) 15` around the parts of the case.
    func tellNumbers(of what: String) async {
        let choices = Self.choices(what)
        choices.onDraw = { Guard.say("\($0)") }
        choices.onPart = { begins, at in Guard.say("\(begins ? "(" : ")") \(at)") }
        _ = await run(0, choices)
    }

    /// A case from its seed, or from the file its numbers are in.
    private static func choices(_ what: String) -> Choices {
        UInt64(what).map(Choices.init(seed:)) ?? Choices(replaying: read(URL(filePath: what)).first ?? [])
    }

    func replay(_ what: String) async {
        let choices = Self.choices(what)
        choices.onNote = { Guard.say($0) }
        exit(await run(0, choices) ? EXIT_SUCCESS : EXIT_FAILURE)
    }

    private func run(_ name: UInt64, _ choices: Choices) async -> Bool {
        Guard.say("> \(name)")
        let complaint = await Self.complaint(target, choices)
        Guard.say(complaint.map { "! \(name) \($0)" } ?? "= \(name)")
        return complaint == nil
    }

    /// Runs a case, returning what was wrong if anything was.
    static func complaint(_ target: FuzzTarget, _ choices: Choices) async -> String? {
        Guard.caseBegins()
        defer { Guard.caseEnds() }
        do { try await target(choices) } catch { return "\(error)".replacing("\n", with: " ") }
        return nil
    }

    nonisolated static func read(_ file: URL) -> [[Int]] {
        let text = (try? String(contentsOf: file, encoding: .utf8)) ?? ""
        return text.split(separator: "\n", omittingEmptySubsequences: false).map { line in
            line.split(separator: " ").compactMap { Int($0) }
        }
    }

    nonisolated static func write(_ cases: [[Int]], to file: URL) throws {
        let text = cases.map { numbers in numbers.map(String.init).joined(separator: " ") }.joined(separator: "\n")
        try Data((text + "\n").utf8).write(to: file, options: .atomic)
    }
}
