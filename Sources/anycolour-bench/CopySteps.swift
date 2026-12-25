import AnyColourCore
import AnyColourUI
import Foundation
import Synchronization

/// Closing a board of which a readable copy is kept: how long that takes, and how long at a time the main thread has no
/// ear for anything else until the copy is there.
@MainActor
enum CopySteps {
    static func report(_ board: Board) async throws {
        print("\n\(board.title), closed with readable copies")
        let root = FileManager.default.temporaryDirectory.appending(path: "bench-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        let folder = root.appending(path: "Copies")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let library = try Library(root: root.appending(path: "Library"))
        var stored = board
        stored.id = try await library.create(title: "Large").id
        // Something has to be cut out of it.
        let cover = Shape(
            kind: .rectangle, frame: Rect(x: 60, y: 60, width: 900, height: 700), fill: .gray, stroke: nil)
        var hiding = Item(content: .shape(cover))
        hiding.meta.cover = true
        stored.items.append(hiding)
        try await library.save(stored)
        let model = try AppModel(root: root.appending(path: "Library"))
        await step("none", model, stored.id)
        for format in CopyFormat.allCases {
            if format == .pdf { await model.readable.choose(folder) } else { await model.readable.use(format) }
            await step(format.rawValue, model, stored.id)
        }
    }

    private static func step(_ name: String, _ model: AppModel, _ id: UUID) async {
        await model.open(id)
        model.editor?.insert(.sticky(Sticky(frame: Rect(x: -300, y: 0, width: 160, height: 160), text: name)))
        await model.flush()
        let watch = MainThreadWatch()
        let closing = await seconds { await model.close() }
        let atClosing = watch.longest
        let copying = await seconds { await model.readable.settle() }
        let label = name.padding(toLength: 10, withPad: " ", startingAt: 0)
        print(
            "  " + label
                + String(
                    format:
                        "close %7.1f ms   copy after %6.1f s   main thread held for %6.1f ms closing, %6.1f ms at most",
                    closing * 1_000, copying, atClosing, watch.stop()))
    }
}

/// Knocks on the main thread all the time, and remembers the longest it had to wait.
private final class MainThreadWatch: Sendable {
    private let state = Mutex((longest: 0.0, isOver: false))

    /// In milliseconds.
    var longest: Double { state.withLock { $0.longest } }

    init() {
        Thread.detachNewThread { [state = Weak(self)] in
            while let watch = state.value, watch.knock() { usleep(500) }
        }
    }

    func stop() -> Double {
        state.withLock { state in
            state.isOver = true
            return state.longest
        }
    }

    private func knock() -> Bool {
        let answer = DispatchSemaphore(value: 0)
        let start = ContinuousClock.now
        DispatchQueue.main.async { answer.signal() }
        answer.wait()
        let time = (ContinuousClock.now - start) / .milliseconds(1)
        return state.withLock { state in
            state.longest = max(state.longest, time)
            return !state.isOver
        }
    }

    private struct Weak: @unchecked Sendable {
        weak var value: MainThreadWatch?

        init(_ value: MainThreadWatch) { self.value = value }
    }
}
