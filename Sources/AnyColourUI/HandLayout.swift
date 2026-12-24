import AnyColourCore
import SwiftUI

extension WritingHand {
    /// The side of the canvas the hand leaves clear.
    var clearSide: HorizontalAlignment { self == .left ? .trailing : .leading }
}

/// The controls in the corners and at the edge of the canvas, on the side the writing hand leaves clear.
/// With no hand to avoid they are spread between both sides.
struct EdgeControls: ViewModifier {
    let model: AppModel
    let controller: CanvasController
    @AppStorage(DrawingSettings.writingHandKey) private var chosen: WritingHand?

    private var side: HorizontalAlignment? { (chosen ?? DrawingSettings.handAtFirst)?.clearSide }

    func body(content: Content) -> some View {
        content
            .overlay(alignment: Alignment(horizontal: side ?? .leading, vertical: .center)) {
                PenShelf(model: model, controller: controller, side: side ?? .leading)
            }
            .overlay(alignment: Alignment(horizontal: side ?? .trailing, vertical: .top)) { TimerChip(model: model) }
            .overlay(alignment: .bottom) { if !isUnderKeyboard { corners } }
    }

    /// While typing, the bottom of the canvas is just above the keyboard, where the bar for formatting text is.
    private var isUnderKeyboard: Bool {
        #if os(iOS)
            controller.editingItem != nil
        #else
            false
        #endif
    }

    /// The zoom stays in the very corner, with the map beside it if both are on one side.
    private var corners: some View {
        HStack(alignment: .bottom, spacing: 0) {
            if side == .trailing { Spacer(minLength: 0) } else if side == .leading { zoom }
            Minimap(model: model, controller: controller)
            if side == .leading { Spacer(minLength: 0) } else if side == .trailing { zoom }
            if side == nil {
                Spacer(minLength: 0)
                zoom
            }
        }
    }

    private var zoom: some View { ZoomMenu(model: model, controller: controller) }
}
