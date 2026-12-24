#if canImport(UIKit)
    import AnyColourCore
    import UIKit

    /// Touches and Pencil gestures. What each one means is decided by `TouchRouting`.
    extension CanvasUIView {
        var routing: TouchRouting {
            TouchRouting(
                tool: controller.tool, pencilDraws: pencilDraws, fingerDraws: fingerDraws,
                editingText: controller.editingItem != nil)
        }

        func pointer(_ phase: PointerWatcher.Phase, _ touch: UITouch) {
            let p = touch.location(in: self)
            let place = Point(x: p.x, y: p.y)
            if phase == .down {
                pencilTouched = touch.type == .pencil
                role = routing.role(pencil: pencilTouched, onHandle: controller.isOnHandle(place))
                if role == .ink { showPicker() } else { becomeFirstResponder() }
            }
            switch role {
            // PencilKit has it.
            case .ink: break
            case .pan:
                let last = touch.previousLocation(in: self)
                controller.viewport.pan(by: Point(x: p.x - last.x, y: p.y - last.y))
            case .tool: forward(phase, at: place, time: touch.timestamp)
            }
        }

        private func forward(_ phase: PointerWatcher.Phase, at place: Point, time: Double) {
            switch phase {
            case .down: controller.pointerDown(at: place, time: time)
            case .moved: controller.pointerMoved(to: place, time: time)
            case .up: controller.pointerUp(at: place, time: time)
            case .cancelled:
                controller.cancelLasso()
                controller.pointerUp(at: place, time: time)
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

        @objc
        func doubleTap(_ gesture: UITapGestureRecognizer) {
            guard controller.tool == .select else { return }
            let p = gesture.location(in: self)
            let place = Point(x: p.x, y: p.y)
            if pencilTouched, pencilDraws {
                controller.pencilDoubleTap(at: place, time: Date.now.timeIntervalSince1970)
            } else {
                controller.doubleClick(at: place)
            }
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
            Task { await model.place(await loading.value, at: point) }
        }
    }
#endif
