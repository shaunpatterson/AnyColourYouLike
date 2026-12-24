#if canImport(UIKit)
    import AnyColourCore
    import PencilKit
    import UIKit

    /// Strokes leave this canvas as soon as they are drawn, so PencilKit's own undo would bring
    /// one back and add it to the board twice. The board's undo is the only one.
    final class CaptureCanvasView: PKCanvasView {
        override var undoManager: UndoManager? { nil }

        override var editingInteractionConfiguration: UIEditingInteractionConfiguration { .none }

        // Nothing stays here to cut or copy: the board behind answers editing commands.
        override func canPerformAction(_: Selector, withSender _: Any?) -> Bool { false }

        /// Stops the stroke being drawn, which then never reaches the board.
        func dropStroke() {
            drawingGestureRecognizer.isEnabled = false
            drawingGestureRecognizer.isEnabled = true
        }

        /// From iPadOS 27 PencilKit opens a menu ("Select All, Insert Space") when a finger is held on ink, and takes
        /// a resting hand for one. No ink stays here to select. Done whenever a touch lands, because PencilKit may
        /// add its recognisers at any time, and well before a hold is long enough.
        func silenceHolds() { silenceHolds(in: self) }

        private func silenceHolds(in view: UIView) {
            for case let hold as UILongPressGestureRecognizer in view.gestureRecognizers ?? []
            where hold !== drawingGestureRecognizer && hold.minimumPressDuration > 0 { hold.isEnabled = false }
            for part in view.subviews { silenceHolds(in: part) }
        }
    }

    /// Reports every touch on the canvas, including those on the ink view that lies over it to catch the Pencil,
    /// without taking them from anyone else.
    final class TouchWatcher: UIGestureRecognizer {
        private let report: (Set<UITouch>, TouchGuard.Phase) -> Void
        private var down: Set<UITouch> = []

        init(report: @escaping (Set<UITouch>, TouchGuard.Phase) -> Void) {
            self.report = report
            super.init(target: nil, action: nil)
            cancelsTouchesInView = false
            delaysTouchesEnded = false
        }

        // PencilKit's drawing gesture must not silence this one.
        override func canBePrevented(by _: UIGestureRecognizer) -> Bool { false }
        override func canPrevent(_: UIGestureRecognizer) -> Bool { false }

        override func touchesBegan(_ touches: Set<UITouch>, with _: UIEvent) {
            down.formUnion(touches)
            report(touches, .down)
        }

        override func touchesMoved(_ touches: Set<UITouch>, with _: UIEvent) { report(touches, .moved) }
        override func touchesEnded(_ touches: Set<UITouch>, with _: UIEvent) { finish(touches, .up) }
        override func touchesCancelled(_ touches: Set<UITouch>, with _: UIEvent) { finish(touches, .cancelled) }

        /// Carries on until the last touch has lifted: a hand may rest there for many strokes of the Pencil.
        private func finish(_ touches: Set<UITouch>, _ phase: TouchGuard.Phase) {
            down.subtract(touches)
            report(touches, phase)
            if down.isEmpty { state = .failed }
        }

        override func reset() {
            super.reset()
            guard !down.isEmpty else { return }
            let left = down
            down = []
            report(left, .cancelled)
        }
    }
#endif
