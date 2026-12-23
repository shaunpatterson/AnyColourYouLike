#if canImport(UIKit)
    import AnyColourCore
    import PencilKit
    import UIKit

    /// Strokes leave this canvas as soon as they are drawn, so PencilKit's own undo would bring
    /// one back and add it to the board twice. The board's undo is the only one.
    final class CaptureCanvasView: PKCanvasView {
        override var undoManager: UndoManager? { nil }

        // Nothing stays here to cut or copy: the board behind answers editing commands.
        override func canPerformAction(_: Selector, withSender _: Any?) -> Bool { false }
    }

    /// Watches touches without taking them from anyone else.
    class TouchWatcher: UIGestureRecognizer {
        // PencilKit's drawing gesture must not silence this one.
        override func canBePrevented(by _: UIGestureRecognizer) -> Bool { false }
        override func canPrevent(_: UIGestureRecognizer) -> Bool { false }
    }

    /// A double tap that still counts while PencilKit is drawing the dots.
    final class PairedTapRecognizer: UITapGestureRecognizer {
        override func canBePrevented(by _: UIGestureRecognizer) -> Bool { false }
    }

    /// Sees whether a stroke ended at rest.
    final class HoldWatcher: TouchWatcher {
        private var rest = CGPoint.zero
        private var restSince = 0.0
        private var endedAt: Double?

        /// Asked when the stroke arrives, which may be before this recognizer hears the touch end.
        var held: Bool { (endedAt ?? CACurrentMediaTime()) - restSince > CanvasController.holdTime }

        override func touchesBegan(_ touches: Set<UITouch>, with _: UIEvent) {
            endedAt = nil
            note(touches)
        }

        override func touchesMoved(_ touches: Set<UITouch>, with _: UIEvent) {
            guard let touch = touches.first else { return }
            let p = touch.location(in: view)
            // A resting tip still jitters by a few points.
            if hypot(p.x - rest.x, p.y - rest.y) > 4 { note(touches) }
        }

        override func touchesEnded(_ touches: Set<UITouch>, with _: UIEvent) {
            endedAt = touches.first?.timestamp
            state = .failed
        }

        override func touchesCancelled(_: Set<UITouch>, with _: UIEvent) { state = .failed }

        private func note(_ touches: Set<UITouch>) {
            guard let touch = touches.first else { return }
            (rest, restSince) = (touch.location(in: view), touch.timestamp)
        }
    }

    /// Follows the first touch anywhere on the canvas, including on the ink view that lies over it
    /// to catch the Pencil. A second touch ends it: that is a pinch, or a palm beside the Pencil.
    final class PointerWatcher: TouchWatcher {
        enum Phase { case down, moved, up, cancelled }

        private let report: (Phase, UITouch) -> Void
        private var tracked: UITouch?

        init(report: @escaping (Phase, UITouch) -> Void) {
            self.report = report
            super.init(target: nil, action: nil)
            cancelsTouchesInView = false
            delaysTouchesEnded = false
        }

        override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
            guard let touch = touches.first, event.allTouches?.count == 1 else {
                finish(.cancelled)
                return
            }
            tracked = touch
            report(.down, touch)
        }

        override func touchesMoved(_ touches: Set<UITouch>, with _: UIEvent) {
            if let tracked, touches.contains(tracked) { report(.moved, tracked) }
        }

        override func touchesEnded(_: Set<UITouch>, with _: UIEvent) { finish(.up) }
        override func touchesCancelled(_: Set<UITouch>, with _: UIEvent) { finish(.cancelled) }

        private func finish(_ phase: Phase) {
            if let tracked { report(phase, tracked) }
            tracked = nil
            state = .failed
        }
    }
#endif
