import AnyColourCore
import SwiftUI

/// The zoom in the corner of the canvas. Being a view of its own, it is all that updates as the board is scrolled.
struct ZoomMenu: View {
    let model: AppModel
    let controller: CanvasController

    var body: some View {
        let percent = ValueSlider.percent(controller.viewport.zoom)
        Menu {
            ZoomItems(model: model)
        } label: {
            Text(percent).monospacedDigit().padding(.horizontal, 8).hitTarget()
        }
        .menuStyle(.button)
        .menuIndicator(.hidden)
        .buttonStyle(.plain)
        .background(.regularMaterial, in: Capsule())
        .fixedSize()
        .padding(8)
        .accessibilityLabel("Zoom")
        .accessibilityValue(percent)
        .accessibilityIdentifier("zoom")
    }
}
