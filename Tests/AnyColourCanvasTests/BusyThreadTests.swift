import AnyColourCore
import Foundation
import Observation
import Synchronization
import Testing

@testable import AnyColourCanvas

/// Holds every thread the system lends, as animations of AppKit have been seen to do.
private final class BusyThreads: Sendable {
    /// Far more than there are.
    private static let count = 400
    private let gate = DispatchSemaphore(value: 0)
    private let opened = DispatchSemaphore(value: 0)
    private let isOpen = Mutex(false)

    /// Lets go by itself in the end, so that a test that stands still fails instead of standing still for good.
    init(atMost limit: DispatchTimeInterval) {
        for _ in 0..<Self.count { DispatchQueue.global(qos: .userInteractive).async { [gate] in gate.wait() } }
        let clock = Thread { [self] in
            if opened.wait(timeout: .now() + limit) == .timedOut { letGo() }
        }
        clock.start()
    }

    /// Whether they were still held.
    @discardableResult
    func letGo() -> Bool {
        let isFirst = isOpen.withLock { isOpen in
            defer { isOpen = true }
            return !isOpen
        }
        if isFirst {
            opened.signal()
            for _ in 0..<Self.count { gate.signal() }
        }
        return isFirst
    }
}

@MainActor
struct BusyThreadTests {
    /// Never awaits while the threads are held: other tests draw ink too.
    @Test func inkComesLaterWhenEveryThreadIsBusy() throws {
        let canvas = Canvas(Board(title: "ink", items: [ink(scrawl(80, 80, ink: "crayon", width: 20, .red))]))
        let bare = try Canvas(Board(title: "none")).draw()
        let hasNews = Mutex(false)
        let busy = BusyThreads(atMost: .seconds(15))
        let before = try withObservationTracking {
            Result { try canvas.draw() }
        } onChange: {
            hasNews.withLock { $0 = true }
        }.get()
        let again = try canvas.draw()
        #expect(throws: Exporter.Failure.missingInk) { _ = try Exporter.png(canvas.editor.board) }
        #expect(busy.letGo(), "drawing came to an end while the threads were busy")
        #expect(difference(before, bare) == 0 && difference(again, bare) == 0, "the ink is still to come")

        try #require(SpareThread.current.hasCome(within: .seconds(30)))
        let after = try canvas.draw()
        #expect(difference(after, bare) > 0, "now it is there")
        #expect(try difference(after, canvas.drawAfresh()) == 0)
        #expect(hasNews.withLock { $0 }, "the view heard that it should draw again")
    }
}
