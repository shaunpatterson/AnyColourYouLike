import Foundation
import Synchronization

/// Watches how much memory the process uses while something runs.
final class PeakMemory: Sendable {
    private struct State {
        var peak = 0.0
        var isDone = false
    }

    private let state = Mutex(State())

    /// The most memory in use at once, in megabytes, and what `body` made.
    @MainActor
    static func during(_ body: () async throws -> Void) async rethrows -> Double {
        let watch = PeakMemory()
        let thread = Thread { watch.look() }
        thread.qualityOfService = .userInteractive
        thread.start()
        defer { watch.state.withLock { $0.isDone = true } }
        try await body()
        return max(watch.state.withLock(\.peak), footprintMB())
    }

    private func look() {
        while state.withLock({ state in
            state.peak = max(state.peak, footprintMB())
            return !state.isDone
        }) {
            Thread.sleep(forTimeInterval: 0.002)
        }
    }
}
