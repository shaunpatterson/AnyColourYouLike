import AnyColourCore
import SwiftUI

/// The menus of the app: what is in each, and what it is called where people see it.
///
/// The menu bar is made from these, and Find a Tool looks through all of them.
@MainActor
enum CommandPlace: CaseIterable {
    case tools, pens, insert, shapes, stickers, edit, format, arrange, zoom
    case export, board, playback, web, assistant, share, sync

    /// Where to find it without searching. An iPad has no menu bar in sight, so there it is the button to touch.
    var title: String {
        #if os(macOS)
            switch self {
            case .tools: "Tools menu"
            case .pens: "Tools menu, Pen"
            case .insert: "Insert menu"
            case .shapes: "Insert menu, Shapes"
            case .stickers: "Insert menu, Stickers"
            case .edit: "Edit menu"
            case .format: "Format menu"
            case .arrange: "Arrange menu"
            case .zoom: "View menu"
            case .export: "File menu"
            case .board: "Board menu"
            case .playback: "Board menu, Playback"
            case .web: "Board menu, Web Page"
            case .assistant: "Board menu, Assistant"
            case .share: "Board menu, Share Live"
            case .sync: "File menu, Sync"
            }
        #else
            switch self {
            case .tools: "Tool strip"
            case .pens: "Pen palette"
            case .insert: "Insert button"
            case .shapes: "Shapes button"
            case .stickers: "Stickers button"
            case .edit, .board: "More button"
            case .format: "Format panel"
            case .arrange: "Format panel, Arrange"
            case .zoom: "Zoom button"
            case .export: "Export button"
            case .playback, .web: "On the card"
            case .assistant: "Assistant button"
            case .share: "Share Live button"
            case .sync: "Your boards, Sync"
            }
        #endif
    }

    // One line for each menu, and the compiler asks for a line when there is a new one.
    @MenuBuilder
    // swiftlint:disable:next cyclomatic_complexity
    func entries(_ board: BoardContext) -> [MenuEntry] {
        let model = board.model
        switch self {
        case .tools: ToolItems(board: board, choices: ToolChoice.all, hasShortcuts: true)
        case .pens: PenItems(board: board)
        case .insert: InsertItems(board: board)
        case .shapes: ShapeItems(board: board)
        case .stickers: StickerItems(model: model)
        case .edit:
            UndoItems(model: model)
            EditItems(model: model)
            FindItem(panels: board.panels)
        case .format: TextFormatItems(board: board)
        case .arrange:
            ArrangeItems(editor: board.editor)
            FrameItems(board: board)
        case .zoom:
            InspectorItem(panels: board.panels)
            AllToolsItem()
            ZoomItems(model: model)
        case .export:
            NewBoardItem(model: model)
            ExportItems(board: board)
            PrintButton(model: model)
        case .board:
            PresentItems(board: board)
            BoardSettingsItem(board: board)
            StartHereItem(model: model)
        case .playback: PlaybackItems(model: model)
        case .web: WebPageItems(model: model)
        case .assistant:
            AssistantItems(
                model: model, editor: board.editor, session: board.assistant,
                isReady: board.assistant.model.unavailableReason == nil)
        case .share: CollaborationItems(model: model, panels: board.panels)
        case .sync: SyncItems(syncing: model.syncing)
        }
    }
}

struct UndoItems: MenuContent {
    let model: AppModel

    var entries: [MenuEntry] {
        MenuCommand("Undo", systemImage: "arrow.uturn.backward") { model.editor?.undo() }.keyboardShortcut("z")
            .disabled(model.editor?.canUndo != true)
        MenuCommand("Redo", systemImage: "arrow.uturn.forward") { model.editor?.redo() }
            .keyboardShortcut("z", modifiers: [.command, .shift])
            .disabled(model.editor?.canRedo != true)
    }
}

struct FindItem: MenuContent {
    let panels: BoardPanels?

    var entries: [MenuEntry] {
        MenuCommand("Find on Board…", systemImage: "magnifyingglass") { panels?.finding.toggle() }
            .keyboardShortcut("f")
            .disabled(panels == nil)
    }
}

struct InspectorItem: MenuContent {
    let panels: BoardPanels?

    var entries: [MenuEntry] {
        MenuCommand(panels?.inspector == true ? "Hide Format Inspector" : "Show Format Inspector") {
            panels?.inspector.toggle()
        }
        .keyboardShortcut("i", modifiers: [.command, .option])
        .disabled(panels == nil)
    }
}

struct StartHereItem: MenuContent {
    let model: AppModel

    var entries: [MenuEntry] {
        MenuCommand("Start Here Board") { Task { await model.startHere() } }.accessibilityIdentifier("startHere")
    }
}

struct NewBoardItem: MenuContent {
    let model: AppModel

    var entries: [MenuEntry] {
        MenuCommand("New Board") { Task { await model.newBoard() } }.keyboardShortcut("n")
    }
}

/// The settings of the board are in the inspector, but only while nothing is selected, which is easy to miss.
struct BoardSettingsItem: MenuContent {
    let board: BoardContext

    var entries: [MenuEntry] {
        MenuCommand("Paper and Board Settings…") {
            board.controller.editingItem = nil
            board.editor.selection = []
            board.panels.inspector = true
        }
        .accessibilityIdentifier("boardSettings")
    }
}
