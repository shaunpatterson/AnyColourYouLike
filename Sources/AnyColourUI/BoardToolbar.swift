import AnyColourCore
import SwiftUI

/// The navigation bar in three groups: undo, sharing, and looking closer. Everything else is under More.
struct BoardToolbar: ToolbarContent {
    let board: BoardContext

    private var editor: Editor { board.editor }

    var body: some ToolbarContent {
        if board.controller.isReading { reading } else { editing }
    }

    /// Nothing that would change the board.
    @ToolbarContentBuilder private var reading: some ToolbarContent {
        ToolbarItemGroup {
            Button("Find", systemImage: "magnifyingglass") { board.panels.finding.toggle() }
                .keyboardShortcut(for: .find)
                .accessibilityIdentifier("find")
            outlineButton
            if board.model.showsPDFs { SelectTextItem(model: board.model) }
            Button("Edit") { board.controller.isReading = false }.accessibilityIdentifier("stopReading")
        }
    }

    private var outlineButton: some View {
        Button("Outline", systemImage: "list.bullet.indent") { OutlineActions(board: board).toggle() }
            .keyboardShortcut(for: .outline)
            .accessibilityAddTraits(board.panels.outline == nil ? [] : .isSelected)
            .accessibilityIdentifier("toolbarOutline")
    }

    @ToolbarContentBuilder private var editing: some ToolbarContent {
        ToolbarItemGroup {
            Button("Undo", systemImage: "arrow.uturn.backward") { editor.undo() }
                .keyboardShortcut(for: .undo)
                .disabled(!editor.canUndo)
                .accessibilityIdentifier("undo")
            Button("Redo", systemImage: "arrow.uturn.forward") { editor.redo() }
                .keyboardShortcut(for: .redo)
                .disabled(!editor.canRedo)
                .accessibilityIdentifier("redo")
        }
        ToolbarSpacer(.fixed)
        ToolbarItemGroup {
            AssistantMenu(model: board.model, editor: editor, session: board.assistant)
            CollaborationMenu(model: board.model, panels: board.panels)
            Menu("Export", systemImage: "square.and.arrow.up") {
                ExportItems(board: board)
                PrintButton(board: board)
            }
            .accessibilityIdentifier("export")
        }
        ToolbarSpacer(.fixed)
        ToolbarItemGroup {
            Button("Find", systemImage: "magnifyingglass") { board.panels.finding.toggle() }
                .keyboardShortcut(for: .find)
                .accessibilityIdentifier("find")
            outlineButton
            Button("Format", systemImage: "paintbrush") { board.panels.inspector.toggle() }
                .accessibilityAddTraits(board.panels.inspector ? .isSelected : [])
                .accessibilityIdentifier("format")
            Menu("More", systemImage: "ellipsis") {
                ToolFinderItem(panels: board.panels, isLinking: board.controller.typing?.canLink == true)
                Divider()
                EditItems(model: board.model)
                GeometryItems(board: board)
                OutlineItems(board: board)
                PresentItems(board: board)
                CoverItems(board: board)
                PassageItems(model: board.model)
                ReadingItem(controller: board.controller, panels: board.panels)
                BoardSettingsItem(board: board)
                KeysItem(board: board)
            }
            .accessibilityIdentifier("more")
        }
    }
}
