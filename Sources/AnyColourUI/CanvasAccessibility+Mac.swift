#if canImport(AppKit)
    import AnyColourCore
    import AppKit

    /// An item on the Mac canvas. AppKit asks about accessibility on the main thread only.
    final class CanvasItemElement: NSAccessibilityElement, @unchecked Sendable {
        private weak var canvas: CanvasNSView?
        private var id = UUID()
        private var box = NSRect.zero

        init(canvas: CanvasNSView) {
            self.canvas = canvas
            super.init()
            setAccessibilityRole(.layoutItem)
            setAccessibilityParent(canvas)
        }

        func show(_ element: CanvasElement) {
            let target = element.id
            id = target
            box = NSRect(
                x: element.frame.x, y: element.frame.y, width: element.frame.width, height: element.frame.height)
            setAccessibilityLabel(element.label)
            setAccessibilitySelected(element.selected)
            setAccessibilityCustomActions(
                element.actions.map { action in
                    NSAccessibilityCustomAction(name: action.name) { [weak canvas] in
                        MainActor.assumeIsolated { canvas?.controller.perform(action, on: target) ?? false }
                    }
                })
        }

        /// In screen coordinates, worked out when asked so that it follows the window.
        override func accessibilityFrame() -> NSRect {
            guard let canvas else { return .zero }
            return NSAccessibility.screenRect(fromView: canvas, rect: box)
        }

        override func accessibilityPerformPress() -> Bool {
            let (view, target) = (canvas, id)
            return MainActor.assumeIsolated { view?.controller.activate(target) ?? false }
        }
    }
#endif
