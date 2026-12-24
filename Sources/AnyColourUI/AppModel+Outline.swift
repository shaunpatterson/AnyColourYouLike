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
        if let box = controller?.selectionWithTitles { bringIntoView(box) }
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

    /// The outline of the board as Markdown, with what its drawings and pictures say.
    func exportOutline() async -> Data? {
        guard let editor else { return nil }
        guard !editor.board.visibleItems.isEmpty else {
            error = "Nothing to export."
            return nil
        }
        await readHandwriting()
        // The board may have closed meanwhile, and what was read is of the one now open.
        guard self.editor === editor else { return nil }
        var outline = editor.outline
        outline.words = inkText.drawings
        return Data(outline.markdown().utf8)
    }
}
