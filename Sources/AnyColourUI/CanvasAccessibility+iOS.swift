#if canImport(UIKit)
    import AnyColourCore
    import UIKit

    /// The canvas as a whole. It sits behind the items and says what the board holds.
    final class CanvasBackgroundElement: UIAccessibilityElement {
        private weak var canvas: CanvasUIView?

        init(canvas: CanvasUIView) {
            self.canvas = canvas
            super.init(accessibilityContainer: canvas)
            accessibilityIdentifier = "canvas"
            accessibilityLabel = "Board canvas"
        }

        override var accessibilityValue: String? {
            get { canvas?.controller.summary }
            set { _ = newValue }
        }
    }

    /// An item on the iPad canvas.
    final class CanvasItemElement: UIAccessibilityElement {
        private weak var canvas: CanvasUIView?
        private(set) var id = UUID()

        init(canvas: CanvasUIView) {
            self.canvas = canvas
            super.init(accessibilityContainer: canvas)
        }

        func show(_ element: CanvasElement) {
            let target = element.id
            id = target
            accessibilityFrameInContainerSpace = CGRect(
                x: element.frame.x, y: element.frame.y, width: element.frame.width, height: element.frame.height)
            accessibilityLabel = element.label
            accessibilityTraits = element.selected ? .selected : []
            accessibilityCustomActions = element.actions.map { action in
                UIAccessibilityCustomAction(name: action.name) { [weak canvas] _ in
                    canvas?.carryOut(action, on: target) ?? false
                }
            }
        }

        override func accessibilityActivate() -> Bool {
            canvas?.controller.activate(id) ?? false
        }
    }

    extension CanvasUIView {
        /// The element of an item, which is brought into sight if it is not.
        private func element(showing id: UUID) -> CanvasItemElement? {
            model.bringIntoView(id)
            return element(of: id)
        }

        private func element(of id: UUID) -> CanvasItemElement? {
            _ = accessibilityElements
            return itemElements.node(id)
        }

        func carryOut(_ action: CanvasElement.Action, on id: UUID) -> Bool {
            guard model.carryOut(action, on: id) else { return false }
            if let target = action.destination {
                UIAccessibility.post(notification: .layoutChanged, argument: element(of: target))
            }
            return true
        }

        func makeRotors() -> [UIAccessibilityCustomRotor] {
            CanvasRotor.allCases.map { kind in
                UIAccessibilityCustomRotor(name: kind.name) { [weak self] search in
                    guard let self,
                        let id = kind.next(
                            after: (search.currentItem.targetElement as? CanvasItemElement)?.id,
                            back: search.searchDirection == .previous, matching: "", in: controller.outline),
                        let element = element(showing: id)
                    else { return nil }
                    return UIAccessibilityCustomRotorItemResult(targetElement: element, targetRange: nil)
                }
            }
        }
    }
#endif
