#if canImport(AppKit)
    import AnyColourCore
    import AppKit

    /// An item on the Mac canvas. AppKit asks about accessibility on the main thread only.
    final class CanvasItemElement: NSAccessibilityElement, NSAccessibilityElementProtocol, @unchecked Sendable {
        private weak var canvas: CanvasNSView?
        private(set) var id = UUID()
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
                        MainActor.assumeIsolated { canvas?.carryOut(action, on: target) ?? false }
                    }
                })
        }

        /// Rotors take only elements that always have one.
        override func accessibilityIdentifier() -> String { super.accessibilityIdentifier() ?? "" }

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

    extension CanvasNSView {
        /// The element of an item, which is brought into sight if it is not.
        func element(showing id: UUID) -> CanvasItemElement? {
            model.bringIntoView(id)
            return element(of: id)
        }

        private func element(of id: UUID) -> CanvasItemElement? {
            _ = accessibilityChildren()
            return itemElements.node(id)
        }

        func carryOut(_ action: CanvasElement.Action, on id: UUID) -> Bool {
            guard model.carryOut(action, on: id) else { return false }
            if let target = action.destination, let element = element(of: target) {
                NSAccessibility.post(element: element, notification: .focusedUIElementChanged)
            }
            return true
        }

        func makeRotors() -> [NSAccessibilityCustomRotor] {
            CanvasRotor.allCases.map { NSAccessibilityCustomRotor(label: $0.name, itemSearchDelegate: self) }
        }
    }

    // AppKit asks about accessibility on the main thread only.
    extension CanvasNSView: @preconcurrency NSAccessibilityCustomRotorItemSearchDelegate {
        func rotor(
            _ rotor: NSAccessibilityCustomRotor, resultFor search: NSAccessibilityCustomRotor.SearchParameters
        ) -> NSAccessibilityCustomRotor.ItemResult? {
            let from = search.currentItem?.targetElement as? CanvasItemElement
            guard let kind = CanvasRotor.allCases.first(where: { $0.name == rotor.label }),
                let id = kind.next(
                    after: from?.id, back: search.searchDirection == .previous, matching: search.filterString,
                    in: controller.outline)
            else { return nil }
            return element(showing: id).map { NSAccessibilityCustomRotor.ItemResult(targetElement: $0) }
        }
    }
#endif
