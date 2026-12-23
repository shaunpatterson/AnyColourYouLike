import AnyColourCore
import SwiftUI
import UniformTypeIdentifiers

/// The open board and its panels, for the menus shared by the toolbar, the tool strip and the menu bar.
@MainActor
struct BoardContext {
    let model: AppModel
    let controller: CanvasController
    let assistant: AssistantSession
    let panels: BoardPanels

    var editor: Editor { controller.editor }

    func export(_ type: UTType, _ data: Data?) {
        panels.exportType = type
        panels.exporting = data.map(ExportedFile.init)
    }

    /// Changes tool, which ends any typing.
    func choose(_ tool: Tool) {
        controller.editingItem = nil
        controller.tool = tool
    }
}

extension BoardContext: @MainActor Equatable {
    /// Every part is an object, so an update that keeps them all is no news to the menu bar.
    static func == (a: Self, b: Self) -> Bool {
        a.model === b.model && a.controller === b.controller && a.assistant === b.assistant && a.panels === b.panels
    }
}

extension FocusedValues {
    /// The board in the window in front, for the menu bar.
    @Entry var board: BoardContext?
}
