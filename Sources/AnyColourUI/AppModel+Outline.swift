import AnyColourCore
import CoreGraphics
import Foundation

extension AppModel {
    /// Hands the board a key. `false` when it does nothing there.
    @discardableResult
    func press(_ key: CanvasKey) -> Bool {
        guard let controller, controller.press(key, in: visibleRect) else { return false }
        revealSelection()
        return true
    }

    /// Scrolls until what is selected can be seen, if it cannot be already.
    func revealSelection() {
        if let box = controller?.passageFocus ?? controller?.roomFocus ?? controller?.selectionWithTitles {
            bringIntoView(box)
        }
    }

    /// Goes further away if what is selected is larger than the view, and else only brings it in sight.
    func showWholeSelection() {
        guard let area = editor?.selectionFrame, let view = visibleRect else { return }
        if area.width > view.width || area.height > view.height { zoomToSelection() } else { revealSelection() }
    }

    /// Scrolls until an item can be seen, if it cannot be already.
    func bringIntoView(_ id: UUID) {
        guard let controller, let item = controller.editor.item(id) else { return }
        bringIntoView(
            item.isContainer ? item.bounds.union(FrameTitle.box(of: item, unit: controller.unit)) : item.bounds)
    }

    private func bringIntoView(_ box: Rect) {
        controller?.viewport.bringIntoView(box, viewWidth: viewSize.width, viewHeight: viewSize.height)
    }
}
