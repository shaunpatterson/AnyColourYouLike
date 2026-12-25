import AnyColourCanvas
import AnyColourCore
import SwiftUI

private extension PictureScale.Corner {
    var title: String {
        switch self {
        case .topLeft: "Top Left"
        case .topRight: "Top Right"
        case .bottomLeft: "Bottom Left"
        case .bottomRight: "Bottom Right"
        }
    }
}

/// Saying how large what a picture shows really is, for maps and plans.
struct PictureScaleItems: MenuContent {
    let model: AppModel
    let controller: CanvasController

    var entries: [MenuEntry] {
        let editor = controller.editor
        let selected = editor.selectedPicture
        let scale = selected?.picture.scale
        MenuCommand("Set Scale of Picture…", systemImage: "ruler") { model.setScaleOfPicture() }
            .disabled(selected == nil || controller.isReading)
            .accessibilityHint("Mark two points on the selected map or plan, and say how far apart they are.")
            .accessibilityIdentifier("setPictureScale")
        SubMenu("Scale Bar", systemImage: "ruler") {
            for corner in [nil] + PictureScale.Corner.allCases {
                MenuCommand(corner?.title ?? "None") {
                    if let id = selected?.id { editor.setScaleBar(corner, of: id) }
                }
                .ticked(scale != nil && scale?.bar == corner)
                .disabled(scale == nil)
                .accessibilityIdentifier("scaleBar-\(corner?.rawValue ?? "none")")
            }
        }
        .disabled(scale == nil)
        MenuCommand("Remove Scale") { if let id = selected?.id { editor.setPictureScale(nil, of: id) } }
            .disabled(scale == nil)
            .accessibilityIdentifier("removePictureScale")
    }
}

extension AppModel {
    /// Puts two points on the selected picture, to say how far apart they really are.
    func setScaleOfPicture() {
        guard let controller, let picture = controller.editor.selectedPicture?.picture else { return }
        let size =
            images.pdf(picture.asset)?.size(ofPage: picture.page ?? 1)
            ?? images[picture.asset].map { CGSize(width: $0.width, height: $0.height) }
        var view = visibleRect
        if let whole = view {
            // Below the bar.
            let room = min(GeometryBar.topRoom / controller.viewport.zoom, whole.height / 2)
            view = Rect(x: whole.x, y: whole.y + room, width: whole.width, height: whole.height - room)
        }
        controller.beginScaling(proportions: size.map { $0.width / $0.height }, in: view)
    }
}
