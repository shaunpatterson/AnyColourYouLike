import Foundation
import Observation
import Synchronization

/// Whether the system has a thread to lend.
///
/// The first time PencilKit draws with an ink, it has the texture read on one of the system's threads, and the main
/// thread waits for that. There are about 80. When something else holds all of them, the wait never ends: animations of
/// closing windows have been seen to, as each holds one until the display has shown it. So whoever is about to draw
/// asks here first, and does without the ink if need be.
@MainActor
@Observable
final class SpareThread {
    static let shared = SpareThread()
    /// Even a very busy Mac hands out a thread long before this.
    private static let patience = DispatchTimeInterval.seconds(2)

    /// Observed, so that a view that had to leave out ink is drawn again once there is a thread.
    private(set) var isMissing = false
    @ObservationIgnored private var request = Request()

    /// Waits a moment for a thread, but only the first time there is none.
    func isThere() -> Bool {
        if isMissing, !hasCome(within: .seconds(0)) { return false }
        let next = Request()
        request = next
        DispatchQueue.global(qos: .userInteractive).async {
            guard next.arrive() else { return }
            Task { @MainActor in self.came(for: next) }
        }
        let isThere = next.wait(Self.patience)
        if isMissing == isThere { isMissing = !isThere }
        return isThere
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
