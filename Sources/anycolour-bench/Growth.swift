import AnyColourCore
import Foundation

/// Whether what people do all the time costs the same however much is on the board.
///
/// Two boards are compared in one run, so the answer is the same on a fast machine and a slow one.
@MainActor
enum Growth {
    private static let sizes = (small: 500, large: 5_000)
    /// How many times slower ten times as many items may make a step. What is on screen is the same on both boards,
    /// so only looking through the list of items can cost more. Today the worst takes 2.7 times as long.
    private static let limit = 4.0
    /// For steps that have to visit every item. Today the worst takes 13 times as long.
    private static let limitForEverything = 20.0
    private static let visitsEverything = [
        "zoom all", "no drawing", "read from disk",
        // The list of all items is one file. Written away from the main thread, so nobody waits for it.
        "autosave after one change",
        // Once at the end of a drag, when every item may have joined or left the frame.
        "let go of the frame", "everything beyond",
    ]
    /// Quicker than this nobody can tell, in milliseconds.
    private static let unnoticeable = 0.5
    /// A busy machine can make a step slow once. A step that has really become slow is slow every time.
    private static let attempts = 3

    /// Whether every step grew no more than it may.
    static func check() async throws -> Bool {
        var failures = try await steps()
        for _ in 1..<attempts where !failures.isEmpty {
            print("\nTrying again: \(failures.keys.sorted().joined(separator: ", "))")
            let again = try await steps()
            failures = failures.filter { again[$0.key] != nil }
        }
        print(failures.isEmpty ? "\nNo step has become slow on large boards." : "\nSlow on large boards:")
        for (name, times) in failures.sorted(by: { $0.key < $1.key }) {
            print(
                String(format: "  %@: %.2f ms, then %.2f ms with ten times the items", name, times.small, times.large))
        }
        return failures.isEmpty
    }

    /// The steps that grew too much.
    private static func steps() async throws -> [String: (small: Double, large: Double)] {
        let small = try await times(sizes.small), large = try await times(sizes.large)
        return small.reduce(into: [:]) { result, step in
            guard let slower = large[step.key], slower > unnoticeable else { return }
            let isWide = visitsEverything.contains { step.key.contains($0) }
            if slower > step.value * (isWide ? limitForEverything : limit) { result[step.key] = (step.value, slower) }
        }
    }

    private static func times(_ size: Int) async throws -> [String: Double] {
        medians = [:]
        try await CanvasSteps.report(SampleBoards.mixed(items: size))
        return medians
    }
}
