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
        @AppStorage(DrawingSettings.pencilDrawsKey) private var pencilDraws = true

        init(model: AppModel, controller: CanvasController, fingerDraws: Bool) {
            (self.model, self.controller, self.fingerDraws) = (model, controller, fingerDraws)
        }

        func makeUIView(context _: Context) -> CanvasUIView { CanvasUIView(model: model, controller: controller) }

        func updateUIView(_ view: CanvasUIView, context _: Context) {
            view.controller = controller
            view.update(fingerDraws: fingerDraws, pencilDraws: pencilDraws)
        }
    }

    /// Board drawing underneath, a transparent PencilKit canvas on top while the Pencil or a finger can draw.
    final class CanvasUIView: UIView, PKCanvasViewDelegate {
        let model: AppModel
        var controller: CanvasController
        private(set) var fingerDraws = true
        private(set) var pencilDraws = true
        /// The tool before the present one, for the Pencil's double tap.
        private(set) var previousTool: Tool?
        private var shownTool: Tool
        private var showsPicker = false
        /// What the touch now on the canvas is doing.
        var role = TouchRouting.Role.tool
        /// Whether the latest touch was the Pencil's.
        var pencilTouched = false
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
        let painter = CanvasPainter()
        lazy var backgroundElement = CanvasBackgroundElement(canvas: self)

        init(model: AppModel, controller: CanvasController) {
            (self.model, self.controller, shownTool) = (model, controller, controller.tool)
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
            addSubview(MediaStage(model: model))
            addSubview(ink)
            hold.cancelsTouchesInView = false
            hold.delaysTouchesEnded = false
            ink.addGestureRecognizer(hold)
            picker.addObserver(ink)

            addGestureRecognizer(PointerWatcher { [weak self] phase, touch in self?.pointer(phase, touch) })
            let pan = UIPanGestureRecognizer(target: self, action: #selector(pan(_:)))
            pan.minimumNumberOfTouches = 2
            pan.allowedScrollTypesMask = .all
            addGestureRecognizer(pan)
            addGestureRecognizer(UIPinchGestureRecognizer(target: self, action: #selector(pinch(_:))))
            let double = PairedTapRecognizer(target: self, action: #selector(doubleTap(_:)))
            double.numberOfTapsRequired = 2
            double.cancelsTouchesInView = false
            addGestureRecognizer(double)
            addInteraction(UIDropInteraction(delegate: self))
            addInteraction(UIPencilInteraction(delegate: self))
        }

        // The menu bar and hardware keyboard send editing commands to the first responder.
        override var canBecomeFirstResponder: Bool { true }

        override func canPerformAction(_ action: Selector, withSender sender: Any?) -> Bool {
            switch action {
            case #selector(paste(_:)), #selector(selectAll(_:)): true
            case #selector(cut(_:)), #selector(copy(_:)), #selector(delete(_:)): !controller.editor.selection.isEmpty
            default: super.canPerformAction(action, withSender: sender)
            }
        }

        override func cut(_: Any?) { model.run(.cut) }
        override func copy(_: Any?) { model.run(.copy) }
        override func paste(_: Any?) { model.run(.paste) }
        override func selectAll(_: Any?) { controller.editor.selectAll() }
        override func delete(_: Any?) { controller.editor.delete() }

        @available(*, unavailable)
        required init?(coder _: NSCoder) { nil }

        override func layoutSubviews() {
            super.layoutSubviews()
            ink.frame = bounds
            if bounds.size != .zero { model.viewSize = bounds.size }
        }

        /// The ink view lies over the board to catch the Pencil, except where the Pencil has something else to do.
        override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
            guard let found = super.hitTest(point, with: event) else { return nil }
            let onHandle = controller.isOnHandle(Point(x: point.x, y: point.y))
            return routing.role(pencil: true, onHandle: onHandle) == .ink ? found : self
        }

        private var isDarkCanvas: Bool {
            traitCollection.userInterfaceStyle == .dark && controller.editor.board.background == .white
        }

        func update(fingerDraws: Bool, pencilDraws: Bool) {
            (self.fingerDraws, self.pencilDraws) = (fingerDraws, pencilDraws)
            let tool = controller.tool
            if tool != shownTool { (previousTool, shownTool) = (shownTool, tool) }
            // The live stroke must look as it will once it is on the board.
            ink.overrideUserInterfaceStyle = isDarkCanvas ? .dark : .light
            let drawing = tool == .pen
            ink.isHidden = routing.role(pencil: true, onHandle: false) != .ink
            ink.drawingPolicy = drawing && fingerDraws ? .anyInput : .pencilOnly
            // SwiftUI is in the middle of an update here, and freezes if the focus moves before it is done.
            if drawing != showsPicker {
                showsPicker = drawing
                picker.setVisible(drawing, forFirstResponder: ink)
                if drawing { Task { showPicker() } }
            }
            setNeedsDisplay()
        }

        /// The pens show while the ink view has the focus, which a text field may have taken since.
        func showPicker() {
            if window != nil, controller.tool == .pen, !ink.isFirstResponder { ink.becomeFirstResponder() }
        }

        override func didMoveToWindow() {
            super.didMoveToWindow()
            Task { showPicker() }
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
                painter.paint(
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
                controller.finishPencil(stroke, heldStill: hold.held)
            }
            controller.editor.endTransaction()
            canvasView.drawing = PKDrawing()
            setNeedsDisplay()
        }
    }
#endif
