import AnyColourCore

extension GeometryTool.Kind {
    var title: String {
        switch self {
        case .setSquare45: "Set Square 45°"
        case .setSquare60: "Set Square 30° and 60°"
        case .protractor: "Protractor"
        case .compass: "Compass"
        }
    }

    var icon: String {
        switch self {
        case .setSquare45, .setSquare60: "triangle"
        case .protractor: "angle"
        case .compass: "circle.dashed"
        }
    }
}

/// Tools that lie on the canvas to draw along or with. Choosing the one that is there puts it away.
struct GeometryItems: MenuContent {
    let board: BoardContext

    var entries: [MenuEntry] {
        SubMenu("Geometry Tools", systemImage: "triangle") {
            for kind in GeometryTool.Kind.allCases {
                MenuCommand(kind.title, systemImage: kind.icon) {
                    board.controller.toggleGeometry(kind, in: free)
                }
                .ticked(board.controller.geometry?.kind == kind)
                .disabled(board.controller.isReading)
                .accessibilityIdentifier("geometry-\(kind)")
            }
        }
    }

    /// What can be seen of the board, below the bar.
    private var free: Rect? {
        guard var rect = board.model.visibleRect else { return nil }
        let room = min(GeometryBar.topRoom / board.controller.viewport.zoom, rect.height / 2)
        (rect.y, rect.height) = (rect.y + room, rect.height - room)
        return rect
    }
}
