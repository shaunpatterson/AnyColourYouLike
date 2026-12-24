import Foundation

/// Runs the targets in turn, a slice of time each, on several processes at once.
actor Campaign {
    private struct Tally {
        var cases = 0
        var seconds = 0.0
        var next: UInt64
        /// How often each kind of failure was seen.
        var failures: [String: Int] = [:]
    }

    private static let slice = 20.0
    private static let casesPerProcess = 2_000

    private let minutes: Double
    private let jobs: Int
    private let seed: UInt64
    private var tallies: [String: Tally] = [:]
    private var turn = 0
    private var wasStopped = false
    private let folder = URL(filePath: ".build/fuzz")

    init(minutes: Double, jobs: Int, seed: UInt64) { (self.minutes, self.jobs, self.seed) = (minutes, jobs, seed) }

    /// `false` if anything failed, or there is a target of which nothing could be tried.
    func run(_ targets: [String]) async -> Bool {
        for name in targets { tallies[name] = Tally(next: seed << 32) }
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        await withTaskGroup { group in
            for _ in 0..<max(1, jobs) { group.addTask { await self.work(on: targets) } }
        }
        report(targets)
        return !wasStopped && tallies.values.allSatisfy { $0.failures.isEmpty && $0.cases > 0 }
    }

    private var spent: Double { tallies.values.reduce(0) { $0 + $1.seconds } }

    private func work(on targets: [String]) async {
        // Each has a turn, however little time there is.
        while !wasStopped, turn < targets.count || spent < minutes * 60 {
            let name = targets[turn % targets.count]
            turn += 1
            let first = tallies[name]?.next ?? 0
            tallies[name]?.next += UInt64(Self.casesPerProcess)
            do { try await runSlice(name, from: first) } catch {
                print("The campaign cannot go on: \(error)")
                wasStopped = true
                return
            }
        }
    }

    private func runSlice(_ name: String, from first: UInt64) async throws {
        let end = first + UInt64(Self.casesPerProcess)
        var start = first
        let allowed = min(Self.slice, max(1, minutes * 60 / Double(tallies.count)))
        var left = allowed
        while start < end, left > 0 {
            let outcome = try await Child.run(["work", name, "\(start)", "\(end - start)", "\(left)"])
            tallies[name]?.cases += outcome.finished
            tallies[name]?.seconds += outcome.seconds
            left -= outcome.seconds
            for failure in outcome.failures + [outcome.fatal].compactMap(\.self) { try await note(failure, in: name) }
            guard let fatal = outcome.fatal else { return }
            start = fatal.name + 1
        }
    }

    private func note(_ failure: Failure, in name: String) async throws {
        let count = tallies[name]?.failures[failure.signature] ?? 0
        tallies[name]?.failures[failure.signature] = count + 1
        guard count == 0 else { return }
        print("\n\(name) \(failure.name): \(failure.complaint)\n  make fuzz TARGET=\(name) SEED=\(failure.name)")
        let drawn = try await Child.run(["draw", name, "\(failure.name)"])
        guard let again = drawn.fatal ?? drawn.failures.first, again.signature == failure.signature else {
            print("  It did not happen again on its own, or not in the same place.")
            return
        }
        let best = try await Shrinking.shrink(name, failure.signature, drawn)
        let file = folder.appending(path: "\(name)-\(failure.name).case")
        try Worker.write([best], to: file)
        print(
            "\(name) \(failure.name): smaller, \(drawn.numbers.count) to \(best.count) numbers\n"
                + "  make fuzz TARGET=\(name) SEED=\(file.relativePath)")
    }

    private func report(_ targets: [String]) {
        print("\ntarget            cases   seconds  cases/s  failures")
        for name in targets {
            guard let tally = tallies[name] else { continue }
            let label = name.padding(toLength: 12, withPad: " ", startingAt: 0)
            let rate = tally.seconds > 0 ? Double(tally.cases) / tally.seconds : 0
            print(
                label + String(format: " %10d %9.0f %8.1f", tally.cases, tally.seconds, rate)
                    + "  \(tally.failures.count) kinds, \(tally.failures.values.reduce(0, +)) times")
        }
        print(
            String(format: "%.0f minutes of fuzzing, %d cases", spent / 60, tallies.values.reduce(0) { $0 + $1.cases }))
        for name in targets where tallies[name]?.cases == 0 { print("  \(name): nothing was tried") }
        for name in targets {
            for (kind, count) in (tallies[name]?.failures ?? [:]).sorted(by: { $0.key < $1.key }) {
                print("  \(name): \(count) × \(kind)")
            }
        }
    }
}
