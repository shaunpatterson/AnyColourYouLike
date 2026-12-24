import AnyColourCore
import AnyColourUI
import AppKit
import SwiftUI

/// The same steps through the real app: mouse events in a window, with everything around the canvas updating too.
@MainActor
enum AppSteps {
    static func report(_ board: Board) async throws {
        print("\n\(board.title), whole app")
        try await withApp(showing: board) { model, window in
            guard let controller = model.controller, let canvas = canvas(in: window.contentView) else { return }
            await drag(controller, canvas)
            await measure("scroll", atMost: 60) { _ in
                controller.viewport.pan(by: Point(x: -6, y: -4))
                show()
            }
            await measure("save and settle", atMost: 1) { _ in
                await model.flush()
                await settle()
            }
        }
    }

    /// How busy the app keeps the processor: with nobody touching it, and for each stroke somebody writes. Counts every
    /// thread, and so also what is saved, read and drawn behind their back.
    static func reportQuiet(_ board: Board) async throws {
        print("\n\(board.title), whole app")
        try await withApp(showing: board) { model, _ in
            guard let controller = model.controller else { return }
            let still = 20.0
            // What opening set off may finish first.
            wait(5)
            let idle = busy { wait(still) }
            print(String(format: "  doing nothing     %6.2f%% of one core", idle / still * 100))

            let strokes = 60
            let middle = controller.viewport.toBoard(Point(x: 300, y: 300))
            controller.tool = .pen
            let writing = busy {
                for i in 0..<strokes {
                    let place = Point(x: middle.x + Double(i % 12) * 14, y: middle.y + Double(i / 12) * 24)
                    controller.editor.addStroke(SampleBoards.stroke(originX: place.x, originY: place.y))
                    wait(0.35)
                }
                wait(5)
            }
            print(String(format: "  writing a stroke  %6.2f ms of processor time", writing / Double(strokes) * 1_000))
        }
    }

    /// Seconds of processor time, on all cores together.
    private static func busy(_ work: () -> Void) -> Double {
        let start = clock_gettime_nsec_np(CLOCK_PROCESS_CPUTIME_ID)
        work()
        return Double(clock_gettime_nsec_np(CLOCK_PROCESS_CPUTIME_ID) - start) / 1e9
    }

    /// Lets the app go about its business, asleep unless it has any.
    private static func wait(_ seconds: Double) {
        let end = Date(timeIntervalSinceNow: seconds)
        while end.timeIntervalSinceNow > 0 { RunLoop.main.run(mode: .default, before: end) }
    }

    private static func withApp(
        showing board: Board, _ steps: (AppModel, NSWindow) async throws -> Void
    ) async throws {
        let root = FileManager.default.temporaryDirectory.appending(path: "bench-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        let library = try Library(root: root)
        var stored = board
        stored.id = try await library.create(title: board.title).id
        try await library.save(stored)

        NSApplication.shared.setActivationPolicy(.accessory)
        let model = try AppModel(root: root)
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 1_400, height: 900), styleMask: [.titled], backing: .buffered,
            defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(rootView: RootView(model: model))
        window.orderFront(nil)
        await settle()
        await measure("open", atMost: 1) { _ in
            await model.open(stored.id)
            show()
        }
        await settle()
        try await steps(model, window)
        await model.close()
        window.close()
    }

    private static func drag(_ controller: CanvasController, _ canvas: NSView) async {
        guard
            let item = controller.editor.board.items.last(where: {
                if case .sticky = $0.content { true } else { false }
            }) ?? controller.editor.board.items.last
        else { return }
        let size = canvas.bounds.size
        let middle = item.bounds.center
        controller.viewport = Viewport(origin: Point(x: middle.x - size.width / 2, y: middle.y - size.height / 2))
        await settle()
        func send(_ type: NSEvent.EventType, _ offset: Double) {
            let p = NSPoint(x: size.width / 2 + offset, y: size.height / 2 + offset / 2)
            guard
                let event = NSEvent.mouseEvent(
                    with: type, location: canvas.convert(p, to: nil), modifierFlags: [], timestamp: 0,
                    windowNumber: canvas.window?.windowNumber ?? 0, context: nil, eventNumber: 0, clickCount: 1,
                    pressure: 1)
            else { return }
            canvas.window?.sendEvent(event)
        }
        send(.leftMouseDown, 0)
        await measure("move a note", atMost: 60) { step in
            send(.leftMouseDragged, Double(step + 2) * 3)
            show()
        }
        send(.leftMouseUp, 200)
    }

    private static func canvas(in view: NSView?) -> NSView? {
        guard let view else { return nil }
        if view.accessibilityIdentifier() == "canvas" { return view }
        return view.subviews.lazy.compactMap { canvas(in: $0) }.first
    }

    /// Runs the main loop until what the last step changed is on screen.
    private static func show() {
        for _ in 0..<4 { RunLoop.main.run(mode: .default, before: .distantPast) }
        CATransaction.flush()
    }

    private static func settle() async {
        for _ in 0..<50 {
            show()
            try? await Task.sleep(for: .milliseconds(20))
        }
    }
}
