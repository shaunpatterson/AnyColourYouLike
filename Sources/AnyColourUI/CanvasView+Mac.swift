#if canImport(AppKit)
    import AnyColourCore
    import AppKit
    import SwiftUI

    struct CanvasView: NSViewRepresentable {
        let model: AppModel
        let controller: CanvasController
        let fingerDraws: Bool
        let focus: CanvasFocus

        func makeNSView(context _: Context) -> CanvasNSView { CanvasNSView(model: model, controller: controller) }

        func updateNSView(_ view: CanvasNSView, context _: Context) {
            view.controller = controller
            view.follow(focus)
            view.needsDisplay = true
        }
    }

    final class CanvasNSView: NSView {
        let model: AppModel
        var controller: CanvasController
        let itemElements = CanvasElementCache<CanvasItemElement>()
        private let painter = CanvasPainter()
        private var focus = CanvasFocus()
        private lazy var rotors = makeRotors()

        override var isFlipped: Bool { true }
        override var acceptsFirstResponder: Bool { true }

        /// The click that brings the window forward also starts a stroke.
        override func acceptsFirstMouse(for _: NSEvent?) -> Bool { true }

        init(model: AppModel, controller: CanvasController) {
            (self.model, self.controller) = (model, controller)
            super.init(frame: .zero)
            clipsToBounds = true
            setAccessibilityElement(true)
            setAccessibilityRole(.layoutArea)
            setAccessibilityIdentifier("canvas")
            setAccessibilityLabel("Board canvas")
            registerForDraggedTypes(GeneralPasteboard.dragTypes)
            addSubview(MediaStage(model: model))
        }

        override func draggingEntered(_: any NSDraggingInfo) -> NSDragOperation { .copy }

        override func performDragOperation(_ sender: any NSDraggingInfo) -> Bool {
            let p = convert(sender.draggingLocation, from: nil)
            return model.accept(drag: sender.draggingPasteboard, at: controller.viewport.toBoard(Point(x: p.x, y: p.y)))
        }

        // The menu bar's Edit commands.
        @objc
        func cut(_: Any?) { model.run(.cut) }

        @objc
        func copy(_: Any?) { model.run(.copy) }

        @objc
        func paste(_: Any?) { model.run(.paste) }

        @available(*, unavailable)
        required init?(coder _: NSCoder) { nil }

        override func accessibilityValue() -> Any? { controller.summary }

        override func accessibilityCustomRotors() -> [NSAccessibilityCustomRotor] { rotors }

        override func accessibilityChildren() -> [Any]? {
            itemElements.nodes(controller, size: bounds.size, words: model.inkText.drawings) {
                CanvasItemElement(canvas: self)
            } update: { node, element in
                node.show(element)
            }
        }

        /// Lets VoiceOver follow the pointer onto an item; the one read last wins where two overlap.
        override func accessibilityHitTest(_ point: NSPoint) -> Any? {
            let hit = MainActor.assumeIsolated {
                (accessibilityChildren() as? [CanvasItemElement])?.last { $0.accessibilityFrame().contains(point) }
            }
            return hit ?? self
        }

        override func layout() {
            super.layout()
            if bounds.size != .zero { model.viewSize = bounds.size }
        }

        override func draw(_: NSRect) {
            guard let context = NSGraphicsContext.current?.cgContext else { return }
            withObservationTracking {
                painter.paint(
                    controller, images: model.images, size: bounds.size,
                    pixelScale: Double(window?.backingScaleFactor ?? 2),
                    dark: controller.editor.board.isDark(
                        inDarkMode: effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua),
                    in: context)
            } onChange: { [weak self] in
                Task { @MainActor in
                    guard let self else { return }
                    self.needsDisplay = true
                    NSAccessibility.post(element: self, notification: .layoutChanged)
                }
            }
        }

        private func location(_ event: NSEvent) -> Point {
            let p = convert(event.locationInWindow, from: nil)
            return Point(x: p.x, y: p.y)
        }

        override func mouseDown(with event: NSEvent) {
            window?.makeFirstResponder(self)
            controller.constrains = event.modifierFlags.contains(.shift)
            if event.clickCount == 2, controller.tool == .select, !controller.isOnGeometry(location(event)) {
                controller.doubleClick(at: location(event))
            } else {
                controller.pointerDown(
                    at: location(event), time: event.timestamp,
                    extending: event.modifierFlags.contains(.shift))
            }
        }

        override func mouseDragged(with event: NSEvent) {
            controller.constrains = event.modifierFlags.contains(.shift)
            controller.pointerMoved(to: location(event), time: event.timestamp)
        }

        override func mouseUp(with event: NSEvent) {
            controller.pointerUp(at: location(event), time: event.timestamp)
        }

        /// Only the boxes of checklists have a menu of their own.
        override func menu(for event: NSEvent) -> NSMenu? {
            controller.checkBox(under: location(event)).map { box in
                .menu(CheckBoxItems(controller: controller, box: box).entries)
            }
        }

        override func scrollWheel(with event: NSEvent) {
            if event.modifierFlags.contains(.command) {
                painter.pinched { [weak self] in self?.needsDisplay = true }
                controller.viewport.zoom(by: 1 + event.scrollingDeltaY / 200, at: location(event))
            } else {
                controller.viewport.pan(by: Point(x: event.scrollingDeltaX, y: event.scrollingDeltaY))
            }
        }

        override func magnify(with event: NSEvent) {
            painter.pinched { [weak self] in self?.needsDisplay = true }
            controller.viewport.zoom(by: 1 + event.magnification, at: location(event))
        }

        // MARK: Keys

        override func keyDown(with event: NSEvent) {
            if CanvasKey(event).map({ model.press($0) }) != true { super.keyDown(with: event) }
        }

        /// Takes the keys when asked to, and when typing on the board ends, unless something else has them by then.
        func follow(_ next: CanvasFocus) {
            let isAsked = next.asked != focus.asked
            let hasTyped = focus.isTyping && !next.isTyping
            focus = next
            guard isAsked || hasTyped else { return }
            // SwiftUI is in the middle of an update here, and the text view is still there.
            Task { [weak self] in
                guard let self, let window, isAsked || isFree(window.firstResponder) else { return }
                window.makeFirstResponder(self)
            }
        }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            Task { [weak self] in
                guard let self, let window, isFree(window.firstResponder) else { return }
                window.makeFirstResponder(self)
            }
        }

        /// Whether nobody has the keys but a view that has gone.
        private func isFree(_ holder: NSResponder?) -> Bool {
            guard let view = holder as? NSView else { return holder == nil || holder === window }
            return view.window == nil
        }
    }

    @MainActor
    extension CanvasKey {
        init?(_ event: NSEvent) {
            let flags = event.modifierFlags
            guard flags.isDisjoint(with: [.command, .control]) else { return nil }
            let (shift, option) = (flags.contains(.shift), flags.contains(.option))
            switch event.specialKey {
            case .delete, .deleteForward: self = .delete
            case .carriageReturn, .enter, .newline: self = .enter
            case .leftArrow: self = .arrow(.left, shift: shift, option: option)
            case .rightArrow: self = .arrow(.right, shift: shift, option: option)
            case .upArrow: self = .arrow(.up, shift: shift, option: option)
            case .downArrow: self = .arrow(.down, shift: shift, option: option)
            default:
                guard let key = event.keystrokes.first, let back = Self.wayAlongLine(key) else { return nil }
                self = .follow(back: back)
            }
        }

        /// Whether a key goes back along a line, or `nil` for one that does not go along it at all.
        private static func wayAlongLine(_ key: Keystroke) -> Bool? {
            let keys = KeyStore.shared
            return key == keys.key(for: .followLine) ? false : key == keys.key(for: .followLineBack) ? true : nil
        }
    }
#endif
