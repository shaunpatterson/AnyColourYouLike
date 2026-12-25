#if canImport(UIKit)
    import AnyColourCore
    import UIKit

    /// Touches and Pencil gestures. What each one means is decided by `TouchGuard` and `TouchRouting`.
    extension CanvasUIView {
        func take(_ touches: Set<UITouch>, _ phase: TouchGuard.Phase) {
            if phase == .down { ink.silenceHolds() }
            answer(controller.touch(touches.map { TouchGuard.Touch($0, phase, in: self) }, settings: settings))
            if phase == .down { inkViewport = controller.viewport }
            waking?.cancel()
            guard let wake = controller.touchWakeTime else { return }
            waking = Task { [weak self] in
                try? await Task.sleep(for: .seconds(max(0, wake - ProcessInfo.processInfo.systemUptime)))
                guard !Task.isCancelled, let self else { return }
                answer(controller.wakeTouches(at: wake))
            }
        }

        private func answer(_ requests: Set<TouchRequest>) {
            for request in requests {
                switch request {
                case .showPens: showPicker()
                case .takeFocus:
                    keysAreElsewhere = false
                    becomeFirstResponder()
                case .pinching: painter.pinched { [weak self] in self?.setNeedsDisplay() }
                case .pencilUsed: DrawingSettings.notePencilUse(in: .standard)
                case .dropFingerInk:
                    // Once PencilKit has all the touches of this moment, or it would start again with the next.
                    Task { [weak self] in
                        guard let self, !controller.pencilIsInking else { return }
                        ink.dropStroke()
                    }
                }
            }
        }

        @objc
        func pan(_ gesture: UIPanGestureRecognizer) {
            let d = gesture.translation(in: self)
            controller.viewport.pan(by: Point(x: d.x, y: d.y))
            gesture.setTranslation(.zero, in: self)
        }

        @objc
        func pinch(_ gesture: UIPinchGestureRecognizer) {
            let p = gesture.location(in: self)
            painter.pinched { [weak self] in self?.setNeedsDisplay() }
            controller.viewport.zoom(by: gesture.scale, at: Point(x: p.x, y: p.y))
            gesture.scale = 1
        }
    }

    private extension TouchGuard.Touch {
        @MainActor
        init(_ touch: UITouch, _ phase: TouchGuard.Phase, in view: UIView) {
            let place = touch.location(in: view)
            let kind: TouchGuard.Kind =
                switch touch.type {
                case .pencil: .pencil
                case .indirectPointer: .pointer
                default: .finger
                }
            self.init(
                id: Int(bitPattern: ObjectIdentifier(touch)), kind: kind, phase: phase,
                place: Point(x: place.x, y: place.y), time: touch.timestamp, radius: touch.majorRadius,
                taps: touch.tapCount)
        }
    }

    /// Double tap and squeeze do what the owner chose in Settings.
    extension CanvasUIView: UIPencilInteractionDelegate {
        func pencilInteraction(_: UIPencilInteraction, didReceiveTap _: UIPencilInteraction.Tap) {
            controller.perform(PencilGesture(UIPencilInteraction.preferredTapAction), previous: previousTool)
        }

        func pencilInteraction(_: UIPencilInteraction, didReceiveSqueeze squeeze: UIPencilInteraction.Squeeze) {
            guard squeeze.phase == .ended else { return }
            controller.perform(PencilGesture(UIPencilInteraction.preferredSqueezeAction), previous: previousTool)
        }
    }

    extension PencilGesture {
        init(_ preferred: UIPencilPreferredAction) {
            self =
                switch preferred {
                case .switchEraser: .switchEraser
                case .switchPrevious: .switchPrevious
                case .showColorPalette, .showInkAttributes, .showContextualPalette: .showPalette
                // The system runs a shortcut itself.
                case .ignore, .runSystemShortcut: .ignore
                @unknown default: .ignore
                }
        }
    }

    /// Only the boxes of checklists have a menu of their own.
    extension CanvasUIView: UIContextMenuInteractionDelegate {
        func contextMenuInteraction(
            _: UIContextMenuInteraction, configurationForMenuAtLocation location: CGPoint
        ) -> UIContextMenuConfiguration? {
            guard let box = controller.checkBox(under: Point(x: location.x, y: location.y)) else { return nil }
            // The finger that asks for the menu is still down, and lifting it would tick the box.
            controller.cancelTouch()
            let items = CheckBoxItems(controller: controller, box: box)
            return UIContextMenuConfiguration(identifier: nil, previewProvider: nil) { _ in .menu(items.entries) }
        }
    }

    /// Pictures, PDFs, words, addresses and files dragged from other apps land where they are dropped.
    extension CanvasUIView: UIDropInteractionDelegate {
        func dropInteraction(_: UIDropInteraction, canHandle session: any UIDropSession) -> Bool {
            session.localDragSession == nil
        }

        func dropInteraction(_: UIDropInteraction, sessionDidUpdate _: any UIDropSession) -> UIDropProposal {
            UIDropProposal(operation: .copy)
        }

        func dropInteraction(_: UIDropInteraction, performDrop session: any UIDropSession) {
            let p = session.location(in: self)
            let point = controller.viewport.toBoard(Point(x: p.x, y: p.y))
            let loading = Incoming.load(session.items.map(\.itemProvider))
            Task { await model.take(dropped: await loading.value, at: point) }
        }
    }
#endif
