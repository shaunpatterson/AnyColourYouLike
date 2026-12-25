import AnyColourCore
import SwiftUI

/// The menus of the app: what is in each, and what it is called where people see it.
///
/// The menu bar is made from these, and Find a Tool looks through all of them.
@MainActor
enum CommandPlace: CaseIterable {
    case tools, pens, insert, shapes, stickers, edit, format, arrange, zoom
    case export, library, board, playback, web, assistant, share, sync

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
            case .zoom, .library: "View menu"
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
            case .library: "Your boards"
            }
        #endif
    }

    // One line for each menu, and the compiler asks for a line when there is a new one.
    @MenuBuilder
    // swiftlint:disable:next cyclomatic_complexity function_body_length
    func entries(_ board: BoardContext) -> [MenuEntry] {
        let model = board.model
        switch self {
        case .tools:
            ToolItems(board: board, choices: ToolChoice.all, hasShortcuts: true)
            #if os(macOS)
                GeometryItems(board: board)
            #endif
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
            SubMenu("Knowledge Map") { MapItems(controller: board.controller) }
        case .zoom:
            InspectorItem(panels: board.panels)
            AllToolsItem()
            #if os(macOS)
                KeysItem(board: board)
            #endif
            ReadingItem(controller: board.controller, panels: board.panels)
            ZoomItems(model: model)
        case .export:
            #if os(macOS)
                NewBoardItem(model: model)
            #endif
            ExportItems(board: board)
            PrintButton(board: board)
        case .board:
            #if !os(macOS)
                GeometryItems(board: board)
            #endif
            OutlineItems(board: board)
            PresentItems(board: board)
            CoverItems(board: board)
            PassageItems(model: model)
            PictureScaleItems(model: model, controller: board.controller)
            BoardSettingsItem(board: board)
            StartHereItem(model: model)
            #if !os(macOS)
                KeysItem(board: board)
            #endif
        case .playback: PlaybackItems(model: model)
        case .web: WebPageItems(model: model)
        case .assistant:
            AssistantItems(
                model: model, editor: board.editor, session: board.assistant,
                isReady: board.assistant.model.unavailableReason == nil)
        case .share: CollaborationItems(model: model, panels: board.panels)
        case .sync: SyncItems(syncing: model.syncing)
        case .library:
            #if !os(macOS)
                NewBoardItem(model: model)
            #endif
            ToDoItem(model: model)
            ArchiveItems(archive: model.archive)
            StorageItem(storage: model.storage)
        }
    }
}
