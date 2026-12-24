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
        let focus: CanvasFocus
        @AppStorage(DrawingSettings.pencilDrawsKey) private var pencilDraws = true
        @AppStorage(DrawingSettings.oneFingerScrollsKey) private var oneFingerScrolls = true
        @AppStorage(DrawingSettings.tapsUndoKey) private var tapsUndo = true

        init(model: AppModel, controller: CanvasController, fingerDraws: Bool, focus: CanvasFocus) {
            (self.model, self.controller, self.fingerDraws, self.focus) = (model, controller, fingerDraws, focus)
        }

        func makeUIView(context _: Context) -> CanvasUIView { CanvasUIView(model: model, controller: controller) }

        func updateUIView(_ view: CanvasUIView, context _: Context) {
            view.controller = controller
            view.update(
                TouchSettings(
                    pencilDraws: pencilDraws, fingerDraws: fingerDraws, oneFingerScrolls: oneFingerScrolls,
                    tapsUndo: tapsUndo))
            view.follow(focus)
        }
    }

    /// Board drawing underneath, a transparent PencilKit canvas on top while the Pencil or a finger can draw.
    final class CanvasUIView: UIView, PKCanvasViewDelegate {
        let model: AppModel
        var controller: CanvasController
        private(set) var settings = TouchSettings(
            pencilDraws: true, fingerDraws: true, oneFingerScrolls: true, tapsUndo: true)
        /// The tool before the present one, for the Pencil's double tap.
        private(set) var previousTool: Tool?
        private var shownTool: Tool
        private var showsPicker = false
        /// Looks again at a finger that is holding still.
        var waking: Task<Void, Never>?
        /// Where the board was when the latest touch landed. A stroke arrives after its touch has lifted, when the
        /// board may already be on the move again.
        var inkViewport: Viewport?
        let ink = CaptureCanvasView()
        private lazy var palette = PenPalette(ink: ink)

        let itemElements = CanvasElementCache<CanvasItemElement>()
        /// Who had the keys when last told.
        var focus = CanvasFocus()
        /// Whether the keys are the outline's, until the canvas is touched.
        var keysAreElsewhere = false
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
            addSubview(MediaStage(model: model))
            addSubview(ink)
            palette.onChange = { [weak self] pens in self?.controller.pens = pens }

            isMultipleTouchEnabled = true
            addGestureRecognizer(TouchWatcher { [weak self] touches, phase in self?.take(touches, phase) })
            // For a trackpad or mouse wheel, which scroll and zoom without touches. Fingers are the guard's.
            let pan = UIPanGestureRecognizer(target: self, action: #selector(pan(_:)))
            pan.allowedScrollTypesMask = .all
            let pinch = UIPinchGestureRecognizer(target: self, action: #selector(pinch(_:)))
            for gesture in [pan, pinch] {
                gesture.allowedTouchTypes = []
                addGestureRecognizer(gesture)
            }
            addInteraction(UIDropInteraction(delegate: self))
            addInteraction(UIContextMenuInteraction(delegate: self))
            addInteraction(UIPencilInteraction(delegate: self))
            accessibilityCustomRotors = makeRotors()
        }

        // The menu bar and hardware keyboard send editing commands to the first responder.
        override var canBecomeFirstResponder: Bool { true }

        /// Nothing is typed here. Without a view of its own that says so, iPadOS brings its keyboard up whenever a menu
        /// opens while the canvas has the keys.
        override var inputView: UIView? { noKeyboard }
        private let noKeyboard = UIView(frame: .zero)

        override var keyCommands: [UIKeyCommand]? {
            controller.editingItem == nil && !keysAreElsewhere ? boardKeys : nil
        }

        /// The system's three-finger taps, pinches and swipes would undo, copy and paste as well.
        override var editingInteractionConfiguration: UIEditingInteractionConfiguration { .none }

        override func canPerformAction(_ action: Selector, withSender sender: Any?) -> Bool {
            switch action {
            case #selector(paste(_:)), #selector(selectAll(_:)): true
            case #selector(cut(_:)), #selector(copy(_:)), #selector(delete(_:)):
                !controller.editor.selection.isEmpty || action == #selector(copy(_:)) && controller.passage != nil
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
            return controller.routing(settings).role(pencil: true, onHandle: onHandle) == .ink ? found : self
        }

        private var isDarkCanvas: Bool {
            controller.editor.board.isDark(inDarkMode: traitCollection.userInterfaceStyle == .dark)
        }

        func update(_ settings: TouchSettings) {
            self.settings = settings
            let tool = controller.tool
            if tool != shownTool { (previousTool, shownTool) = (shownTool, tool) }
            // The live stroke must look as it will once it is on the board.
            ink.overrideUserInterfaceStyle = isDarkCanvas ? .dark : .light
            let drawing = tool == .pen
            ink.isHidden = controller.routing(settings).role(pencil: true, onHandle: false) != .ink
            ink.drawingPolicy = drawing && settings.fingerDraws ? .anyInput : .pencilOnly
            let pens = controller.pens
            Task { palette.show(pens) }
            // SwiftUI is in the middle of an update here, and freezes if the focus moves before it is done.
            if drawing != showsPicker {
                showsPicker = drawing
                palette.setVisible(drawing)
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
                let items = itemElements.nodes(controller, size: bounds.size, words: model.inkText.drawings) {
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
            let viewport = inkViewport ?? controller.viewport
            let held = controller.strokeWasHeld(at: ProcessInfo.processInfo.systemUptime)
            let toBoard = CGAffineTransform(scaleX: 1 / viewport.zoom, y: 1 / viewport.zoom)
                .concatenating(CGAffineTransform(translationX: viewport.origin.x, y: viewport.origin.y))
            controller.editor.beginTransaction()
            for captured in strokes {
                var stroke = Stroke(captured)
                let t = captured.transform.concatenating(toBoard)
                stroke.transform = .init(a: t.a, b: t.b, c: t.c, d: t.d, tx: t.tx, ty: t.ty)
                controller.finishPencil(stroke, heldStill: held)
            }
            controller.editor.endTransaction()
            canvasView.drawing = PKDrawing()
            setNeedsDisplay()
        }
    }
#endif
