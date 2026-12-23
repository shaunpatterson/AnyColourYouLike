#if canImport(UIKit)
    import AnyColourCanvas
    import AnyColourCore
    import PencilKit
    import SwiftUI
    import UIKit

    struct CanvasView: UIViewRepresentable {
        let model: AppModel
        let controller: CanvasController
        let fingerDraws: Bool

        func makeUIView(context _: Context) -> CanvasUIView { CanvasUIView(model: model, controller: controller) }

        func updateUIView(_ view: CanvasUIView, context _: Context) {
            view.controller = controller
            view.update(tool: controller.tool, fingerDraws: fingerDraws)
        }
    }

    /// Strokes leave this canvas as soon as they are drawn, so PencilKit's own undo would bring
    /// one back and add it to the board twice. The board's undo is the only one.
    private final class CaptureCanvasView: PKCanvasView {
        override var undoManager: UndoManager? { nil }
    }

    /// Watches touches on the ink canvas, without taking them, to see whether a stroke ended at rest.
    private final class HoldWatcher: UIGestureRecognizer {
        private var rest = CGPoint.zero
        private var restSince = 0.0
        private var endedAt: Double?

        /// Asked when the stroke arrives, which may be before this recognizer hears the touch end.
        var held: Bool { (endedAt ?? CACurrentMediaTime()) - restSince > CanvasController.holdTime }

        // PencilKit's drawing gesture must not silence this one.
        override func canBePrevented(by _: UIGestureRecognizer) -> Bool { false }
        override func canPrevent(_: UIGestureRecognizer) -> Bool { false }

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

    /// Board drawing underneath, a transparent PencilKit canvas on top while the pen is selected.
    final class CanvasUIView: UIView, PKCanvasViewDelegate {
        private let model: AppModel
        var controller: CanvasController
        private let ink = CaptureCanvasView()
        /// Pens and the ruler only: PencilKit's eraser and lasso would have nothing to act on.
        private let picker = PKToolPicker(toolItems: [
            PKToolPickerInkingItem(type: .pen), PKToolPickerInkingItem(type: .monoline),
            PKToolPickerInkingItem(type: .pencil), PKToolPickerInkingItem(type: .marker),
            PKToolPickerInkingItem(type: .fountainPen), PKToolPickerInkingItem(type: .crayon),
            PKToolPickerInkingItem(type: .watercolor), PKToolPickerRulerItem(),
        ])

        private let hold = HoldWatcher()

        let itemElements = CanvasElementCache<CanvasItemElement>()
        lazy var backgroundElement = CanvasBackgroundElement(canvas: self)

        init(model: AppModel, controller: CanvasController) {
            (self.model, self.controller) = (model, controller)
            super.init(frame: .zero)
            isOpaque = true
            contentMode = .redraw
            clipsToBounds = true

            ink.backgroundColor = .clear
            ink.isOpaque = false
            ink.isScrollEnabled = false
            ink.delegate = self
            ink.isHidden = true
            picker.colorUserInterfaceStyle = .light
            addSubview(ink)
            hold.cancelsTouchesInView = false
            hold.delaysTouchesEnded = false
            ink.addGestureRecognizer(hold)
            picker.addObserver(ink)

            let pan = UIPanGestureRecognizer(target: self, action: #selector(pan(_:)))
            pan.minimumNumberOfTouches = 2
            pan.allowedScrollTypesMask = .all
            addGestureRecognizer(pan)
            addGestureRecognizer(UIPinchGestureRecognizer(target: self, action: #selector(pinch(_:))))
            let double = UITapGestureRecognizer(target: self, action: #selector(doubleTap(_:)))
            double.numberOfTapsRequired = 2
            double.cancelsTouchesInView = false
            addGestureRecognizer(double)
            addInteraction(UIDropInteraction(delegate: self))
        }

        // The menu bar and hardware keyboard send editing commands to the first responder.
        override var canBecomeFirstResponder: Bool { true }

        override func canPerformAction(_ action: Selector, withSender sender: Any?) -> Bool {
            switch action {
            case #selector(paste(_:)): true
            case #selector(cut(_:)), #selector(copy(_:)): !controller.editor.selection.isEmpty
            default: super.canPerformAction(action, withSender: sender)
            }
        }

        override func cut(_: Any?) { model.run(.cut) }
        override func copy(_: Any?) { model.run(.copy) }
        override func paste(_: Any?) { model.run(.paste) }

        @available(*, unavailable)
        required init?(coder _: NSCoder) { nil }

        override func layoutSubviews() {
            super.layoutSubviews()
            ink.frame = bounds
            if bounds.size != .zero { model.viewSize = bounds.size }
        }

        private var isDarkCanvas: Bool {
            traitCollection.userInterfaceStyle == .dark && controller.editor.board.background == .white
        }

        func update(tool: Tool, fingerDraws: Bool) {
            // The live stroke must look as it will once it is on the board.
            ink.overrideUserInterfaceStyle = isDarkCanvas ? .dark : .light
            let drawing = tool == .pen
            ink.isHidden = !drawing
            ink.drawingPolicy = fingerDraws ? .anyInput : .pencilOnly
            picker.setVisible(drawing, forFirstResponder: ink)
            if drawing { ink.becomeFirstResponder() }
            setNeedsDisplay()
        }

        /// The canvas first, then what is on it in reading order.
        override var accessibilityElements: [Any]? {
            get {
                backgroundElement.accessibilityFrameInContainerSpace = bounds
                let items = itemElements.nodes(controller, size: bounds.size) {
                    CanvasItemElement(canvas: self)
                } update: { node, element in
                    node.show(element)
                }
                return [backgroundElement] + items
            }
            set { _ = newValue }
        }

        override func draw(_: CGRect) {
            guard let context = UIGraphicsGetCurrentContext() else { return }
            withObservationTracking {
                CanvasPainter.paint(
                    controller, images: model.images, size: bounds.size,
                    pixelScale: traitCollection.displayScale,
                    dark: isDarkCanvas, in: context)
            } onChange: { [weak self] in
                Task { @MainActor in
                    self?.setNeedsDisplay()
                    if UIAccessibility.isVoiceOverRunning || UIAccessibility.isSwitchControlRunning {
                        UIAccessibility.post(notification: .layoutChanged, argument: nil)
                    }
                }
            }
        }

        /// Moves finished strokes out of PencilKit into the board, mapped from screen to board coordinates.
        func canvasViewDrawingDidChange(_ canvasView: PKCanvasView) {
            let strokes = canvasView.drawing.strokes
            guard !strokes.isEmpty else { return }
            let viewport = controller.viewport
            let toBoard = CGAffineTransform(scaleX: 1 / viewport.zoom, y: 1 / viewport.zoom)
                .concatenating(CGAffineTransform(translationX: viewport.origin.x, y: viewport.origin.y))
            controller.editor.beginTransaction()
            for captured in strokes {
                var stroke = Stroke(captured)
                let t = captured.transform.concatenating(toBoard)
                stroke.transform = .init(a: t.a, b: t.b, c: t.c, d: t.d, tx: t.tx, ty: t.ty)
                controller.commit(stroke, heldStill: hold.held)
            }
            controller.editor.endTransaction()
            canvasView.drawing = PKDrawing()
            setNeedsDisplay()
        }

        private func location(_ touch: UITouch) -> Point {
            let p = touch.location(in: self)
            return Point(x: p.x, y: p.y)
        }

        override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
            guard let touch = touches.first, event?.allTouches?.count == 1 else { return }
            becomeFirstResponder()
            controller.pointerDown(at: location(touch), time: touch.timestamp)
        }

        override func touchesMoved(_ touches: Set<UITouch>, with _: UIEvent?) {
            guard let touch = touches.first else { return }
            controller.pointerMoved(to: location(touch), time: touch.timestamp)
        }

        override func touchesEnded(_ touches: Set<UITouch>, with _: UIEvent?) {
            guard let touch = touches.first else { return }
            controller.pointerUp(at: location(touch), time: touch.timestamp)
        }

        override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
            controller.cancelLasso()
            touchesEnded(touches, with: event)
        }

        @objc
        private func pan(_ gesture: UIPanGestureRecognizer) {
            let d = gesture.translation(in: self)
            controller.viewport.pan(by: Point(x: d.x, y: d.y))
            gesture.setTranslation(.zero, in: self)
        }

        @objc
        private func pinch(_ gesture: UIPinchGestureRecognizer) {
            let p = gesture.location(in: self)
            controller.viewport.zoom(by: gesture.scale, at: Point(x: p.x, y: p.y))
            gesture.scale = 1
        }

        @objc
        private func doubleTap(_ gesture: UITapGestureRecognizer) {
            guard controller.tool == .select else { return }
            let p = gesture.location(in: self)
            controller.doubleClick(at: Point(x: p.x, y: p.y))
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
