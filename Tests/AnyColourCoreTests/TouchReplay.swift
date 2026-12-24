import Foundation

@testable import AnyColourCore

/// Plays touches on a canvas, one after another, and shows what became of the board. Times are in seconds, and it
/// was second 100 of 1970 when they began.
final class TouchReplay {
    let controller: CanvasController
    var settings = TouchSettings(pencilDraws: true, fingerDraws: false, oneFingerScrolls: true, tapsUndo: true)
    var requests: Set<TouchRequest> = []
    private var places: [String: Point] = [:]
    private var ids: [String: Int] = [:]
    private var now = 0.0

    init(_ tool: Tool) {
        controller = CanvasController(editor: Editor(board: Board(title: "b")))
        controller.tool = tool
    }

    var editor: Editor { controller.editor }
    var origin: Point { controller.viewport.origin }
    var zoom: Double { controller.viewport.zoom }

    private func send(_ names: [(String, Point)], _ phase: TouchGuard.Phase, at time: Double, radius: Double, taps: Int)
    {
        // A finger that holds still long enough is noticed without its moving.
        if let wake = controller.touchWakeTime, wake < time {
            requests.formUnion(controller.wakeTouches(at: wake))
        }
        now = time
        let touches = names.map { name, place in
            TouchGuard.Touch(
                id: ids[name] ?? 0, kind: name == "pencil" ? .pencil : name == "mouse" ? .pointer : .finger,
                phase: phase, place: place, time: time, radius: radius, taps: taps)
        }
        requests.formUnion(controller.touch(touches, settings: settings, date: 100 + time))
    }

    // A replay reads best when it names only what matters to it.
    // swiftlint:disable discouraged_default_parameter

    /// Lands touches named `pencil`, `mouse`, or anything else for a finger or part of a hand.
    func down(_ names: String..., at time: Double, x: Double = 400, y: Double = 400, radius: Double = 15) {
        // Beside one another, a hand's width apart.
        for (i, name) in names.enumerated() {
            places[name] = Point(x: x + Double(i) * 200, y: y)
            ids[name] = (ids.values.max() ?? 0) + 1
        }
        send(names.map { ($0, places[$0] ?? .zero) }, .down, at: time, radius: radius, taps: 1)
    }

    /// Moves touches together, in ten steps ending at `time`.
    func move(_ names: String..., by shift: Point, at time: Double, radius: Double = 15) {
        move(names.map { ($0, shift) }, at: time, radius: radius)
    }

    func move(_ shifts: [(String, Point)], at time: Double, radius: Double = 15) {
        let (steps, began) = (10, now)
        for step in 1...steps {
            let part = 1 / Double(steps)
            for (name, shift) in shifts {
                places[name] = (places[name] ?? .zero) + Point(x: shift.x * part, y: shift.y * part)
            }
            send(
                shifts.map { ($0.0, places[$0.0] ?? .zero) }, .moved, at: began + (time - began) * Double(step) * part,
                radius: radius, taps: 1)
        }
    }

    func up(_ names: String..., at time: Double, taps: Int = 1) { end(names, .up, at: time, taps: taps) }
    func cancel(_ names: String..., at time: Double) { end(names, .cancelled, at: time, taps: 1) }

    private func end(_ names: [String], _ phase: TouchGuard.Phase, at time: Double, taps: Int) {
        send(names.map { ($0, places[$0] ?? .zero) }, phase, at: time, radius: 15, taps: taps)
    }

    // swiftlint:enable discouraged_default_parameter

    /// Lets time pass with nothing moving.
    func wait(until time: Double) {
        if let wake = controller.touchWakeTime, wake <= time {
            requests.formUnion(controller.wakeTouches(at: wake))
        }
        now = time
    }

    /// Everything said since the last time this was asked.
    func newRequests() -> Set<TouchRequest> {
        defer { requests = [] }
        return requests
    }

    @discardableResult
    func note(_ x: Double, _ y: Double) -> UUID {
        editor.insert(.sticky(Sticky(frame: Rect(x: x, y: y, width: 100, height: 100))), select: false)
    }
}
