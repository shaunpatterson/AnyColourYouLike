import AnyColourCore
import SwiftUI

/// The menu bar. Everything on the toolbar and the tool strip is here too, with its shortcut.
public struct BoardCommands: Commands {
    private let model: AppModel
    @FocusedValue(\.board) private var board

    public init(model: AppModel) {
        self.model = model
    }

    public var body: some Commands {
        fileCommands
        editCommands
        CommandGroup(after: .toolbar) {
            InspectorItem(panels: board?.panels)
            AllToolsItem()
            KeysItem(board: board)
            Divider()
            ReadingItem(controller: model.controller, panels: board?.panels)
            ZoomItems(model: model).disabled(model.editor == nil)
            Divider()
            ToDoItem(model: model)
            Divider()
        }
        CommandMenu("Insert") {
            menu(.insert)
            Divider()
            Menu("Shapes") { menu(.shapes) }
            Menu("Stickers") { menu(.stickers) }
        }
        CommandMenu("Tools") {
            menu(.tools)
            Divider()
            Menu("Pen") { menu(.pens) }
        }
        CommandMenu("Arrange") { menu(.arrange) }
        CommandMenu("Board") {
            menu(.board)
            Divider()
            Menu("Playback") { menu(.playback) }
            Menu("Web Page") { menu(.web) }
            if let board { AssistantMenu(model: model, editor: board.editor, session: board.assistant) }
            Menu("Share Live") { menu(.share) }
        }
        CommandGroup(before: .help) {
            StartHereItem(model: model, isSecond: true)
            ToolFinderItem(panels: board?.panels, isLinking: board?.controller.typing?.canLink == true)
        }
    }

    private func menu(_ place: CommandPlace) -> some View { PlaceMenu(board: board, place: place) }

    @CommandsBuilder private var fileCommands: some Commands {
        // Every window shows the same open board, so a new board is worth more than a new window.
        CommandGroup(replacing: .newItem) { NewBoardItem(model: model) }
        CommandGroup(replacing: .importExport) {
            Menu("Export") { BoardMenu(board: board) { ExportItems(board: $0) } }
            Menu("Library") {
                ArchiveItems(archive: model.archive)
                StorageItem(storage: model.storage)
            }
            Menu("Sync") { SyncItems(syncing: model.syncing) }
        }
        CommandGroup(replacing: .printItem) {
            if let board { PrintButton(board: board) } else { Button("Print…") {}.disabled(true) }
        }
    }

    @CommandsBuilder private var editCommands: some Commands {
        CommandGroup(replacing: .undoRedo) { UndoItems(model: model) }
        #if os(macOS)
            CommandGroup(replacing: .pasteboard) { EditItems(model: model) }
        #else
            // iPadOS sends its own Cut, Copy and Paste to whatever is being used: a field or the canvas.
            CommandGroup(after: .pasteboard) {
                PasteNotesItem(model: model)
                BoardEditItems(model: model)
            }
        #endif
        CommandGroup(after: .pasteboard) { FindItem(panels: board?.panels) }
        CommandGroup(replacing: .textFormatting) { menu(.format) }
    }
}

/// A view of its own, so that only the menu that changed is worked out again.
private struct PlaceMenu: View {
    let board: BoardContext?
    let place: CommandPlace

    var body: some View { BoardMenu(board: board) { MenuEntries(entries: place.entries($0)) } }
}

/// A menu that can still be opened, and says why it is empty, when no board is open.
private struct BoardMenu<Items: View>: View {
    let board: BoardContext?
    @ViewBuilder let items: (BoardContext) -> Items

    var body: some View {
        if let board {
            items(board)
        } else {
            Button("No Board Open") {}.disabled(true)
        }
    }
}
