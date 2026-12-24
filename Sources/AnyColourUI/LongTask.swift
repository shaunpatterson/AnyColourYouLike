import AnyColourCore
import Foundation
import Observation
import Synchronization

/// Something that may take a while, how far it has come, and a way to stop it. One thing at a time.
@MainActor
@Observable
public final class LongTask {
    /// What there is to say when something has finished.
    struct Notice: Equatable {
        var title: String
        var message: String
    }

    /// Showing progress for something that is over at once would only distract.
    private static let patience = Duration.seconds(1)

    /// What is going on, such as "Exporting PDF…".
    private(set) var title: String?
    /// From 0 to 1.
    private(set) var fraction = 0.0
    /// Whether it has gone on long enough to be worth showing.
    private(set) var isShown = false
    var notice: Notice?
    /// Passes the time before it is shown. Replaced in tests.
    @ObservationIgnored var wait: @MainActor () async throws -> Void = { try await Task.sleep(for: patience) }
    @ObservationIgnored private var stop: () -> Void = {
        // Nothing is running.
    }

    var isRunning: Bool { title != nil }

    /// Does `work`, unless something else is still going on. `isQuiet` work is never shown over the window.
    func run<T: Sendable>(
        _ title: String, isQuiet: Bool,
        _ work: @escaping @Sendable (@escaping ProgressReport) async throws -> T
    ) async throws -> T {
        guard !isRunning else { throw Busy() }
        (self.title, fraction) = (title, 0)
        let steps = Steps { [weak self] fraction in
            Task { @MainActor in self?.advance(to: fraction) }
        }
        let task = Task { try await work { steps.report($0) } }
        stop = { task.cancel() }
        let waiting = Task {
            try await wait()
            // It may have been over just as the work ended.
            try Task.checkCancellation()
            isShown = !isQuiet
        }
        defer {
            waiting.cancel()
            (self.title, isShown, stop) = (nil, false, {})
        }
        return try await withTaskCancellationHandler {
            try await task.value
        } onCancel: {
            task.cancel()
        }
    }

    func cancel() { stop() }

    func note(_ lines: [String]) {
        if !lines.isEmpty { notice = Notice(title: "Export Finished", message: lines.joined(separator: "\n")) }
    }

    /// Reports take their time to get here, and may overtake each other.
    private func advance(to fraction: Double) {
        if isRunning { self.fraction = max(self.fraction, fraction) }
    }

    struct Busy: LocalizedError {
        var errorDescription: String? { "Something else is still going on. Wait until it has finished, or cancel it." }
    }

    /// Passes on only what makes a visible difference: there can be thousands of reports a second.
    private final class Steps: Sendable {
        private let last = Mutex(0)
        private let pass: ProgressReport

        init(_ pass: @escaping ProgressReport) { self.pass = pass }

        func report(_ fraction: Double) {
            let percent = fraction.isFinite ? Int(fraction * 100) : 0
            let isNews = last.withLock { last in
                defer { last = max(last, percent) }
                return percent > last
            }
            if isNews { pass(Double(percent) / 100) }
        }
    }
}
