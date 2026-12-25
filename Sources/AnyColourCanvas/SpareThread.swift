import Foundation
import Observation
import Synchronization

/// Whether the system has a thread to lend.
///
/// The first time PencilKit draws with an ink, it has the texture read on one of the system's threads, and the main
/// thread waits for that. There are about 80. When something else holds all of them, the wait never ends: animations of
/// closing windows have been seen to, as each holds one until the display has shown it. So whoever is about to draw
/// asks here first. The screen then does without the ink for now, and a file is not made without it.
@MainActor
@Observable
final class SpareThread {
    private static let pause = DispatchTimeInterval.milliseconds(50)

    typealias Lend = @Sendable (@escaping @Sendable () -> Void) -> Void

    /// The one for this task. Tests have some that never come, without holding up whatever else is drawn.
    @TaskLocal static var current = SpareThread(patience: .seconds(2), longPatience: .seconds(30)) { work in
        DispatchQueue.global(qos: .userInteractive).async(execute: work)
    }

    /// How long the main thread stands still for one. Even a very busy Mac hands out a thread long before this.
    private let patience: DispatchTimeInterval
    /// How long a file waits for one.
    private let longPatience: Duration
    private let lend: Lend

    /// Observed, so that a view that had to leave out ink is drawn again once there is a thread.
    private(set) var isMissing = false
    @ObservationIgnored private var request = Request()

    nonisolated init(patience: DispatchTimeInterval, longPatience: Duration, lend: @escaping Lend) {
        (self.patience, self.longPatience, self.lend) = (patience, longPatience, lend)
    }

    /// Waits a moment for a thread, but only the first time there is none.
    func isThere() -> Bool {
        if isMissing, !hasCome(within: .seconds(0)) { return false }
        let next = Request()
        request = next
        lend {
            guard next.arrive() else { return }
            Task { @MainActor in self.came(for: next) }
        }
        let isThere = next.wait(patience)
        if isMissing == isThere { isMissing = !isThere }
        return isThere
    }

    /// Does `draw` again until it says that no ink was left out. The main thread goes on meanwhile.
    ///
    /// Waits on the main thread's own clock: a thread for it is just what there may not be.
    func insist(_ draw: () -> Bool) async throws {
        let end = ContinuousClock.now + longPatience
        while !draw() {
            repeat {
                try Task.checkCancellation()
                guard ContinuousClock.now < end else { throw Exporter.Failure.missingInk }
                await withCheckedContinuation { next in
                    DispatchQueue.main.asyncAfter(deadline: .now() + Self.pause) { next.resume() }
                }
            } while !hasCome(within: .seconds(0))
        }
    }

    /// Whether the thread last asked for comes in time.
    func hasCome(within time: DispatchTimeInterval) -> Bool { request.wait(time) }

    private func came(for asked: Request) {
        if asked === request, isMissing { isMissing = false }
    }

    private final class Request: Sendable {
        private let signal = DispatchSemaphore(value: 0)
        private let state = Mutex((hasCome: false, isLate: false))

        /// Returns whether nobody waits for it any more.
        func arrive() -> Bool {
            signal.signal()
            return state.withLock { state in
                state.hasCome = true
                return state.isLate
            }
        }

        func wait(_ time: DispatchTimeInterval) -> Bool {
            if state.withLock({ $0.hasCome }) || signal.wait(timeout: .now() + time) == .success { return true }
            return state.withLock { state in
                state.isLate = true
                return state.hasCome
            }
        }
    }
}
