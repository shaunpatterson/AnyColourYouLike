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
            get { canvas?.controller.editor.board.summary }
            set { _ = newValue }
        }
    }

    /// An item on the iPad canvas.
    final class CanvasItemElement: UIAccessibilityElement {
        private weak var canvas: CanvasUIView?
        private var id = UUID()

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
                    canvas?.controller.perform(action, on: target) ?? false
                }
            }
        }

        override func accessibilityActivate() -> Bool {
            canvas?.controller.activate(id) ?? false
        }
    }
#endif
