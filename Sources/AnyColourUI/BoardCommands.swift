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
            Button(board?.panels.inspector == true ? "Hide Format Inspector" : "Show Format Inspector") {
                board?.panels.inspector.toggle()
            }
            .keyboardShortcut("i", modifiers: [.command, .option])
            .disabled(board == nil)
            Divider()
            ZoomItems(model: model).disabled(model.editor == nil)
            Divider()
        }
        CommandMenu("Insert") {
            BoardMenu(board: board) { board in
                InsertItems(board: board)
                Divider()
                Menu("Shapes") { ShapeItems(board: board) }
                Menu("Stickers") { StickerItems(model: model) }
            }
        }
        CommandMenu("Tools") {
            BoardMenu(board: board) { board in
                ToolItems(board: board, choices: ToolChoice.all, hasShortcuts: true)
                #if os(macOS)
                    Divider()
                    Menu("Pen") { PenItems(board: board) }
                #endif
            }
        }
        CommandMenu("Arrange") {
            BoardMenu(board: board) { board in
                ArrangeItems(editor: board.editor)
                FrameItems(board: board)
            }
        }
        CommandMenu("Board") {
            BoardMenu(board: board) { board in
                PresentItems(board: board)
                Menu("Playback") { PlaybackItems(model: model) }
                Divider()
                AssistantMenu(model: model, editor: board.editor, session: board.assistant)
                Menu("Share Live") { CollaborationItems(model: model, panels: board.panels) }
            }
        }
    }

    @CommandsBuilder private var fileCommands: some Commands {
        // Every window shows the same open board, so a new board is worth more than a new window.
        CommandGroup(replacing: .newItem) {
            Button("New Board") { Task { await model.newBoard() } }.keyboardShortcut("n")
        }
        CommandGroup(replacing: .importExport) {
            Menu("Export") { BoardMenu(board: board) { ExportItems(board: $0) } }
            Menu("Sync") { SyncItems(syncing: model.syncing) }
        }
        CommandGroup(replacing: .printItem) { PrintButton(model: model).disabled(model.editor == nil) }
    }

    @CommandsBuilder private var editCommands: some Commands {
        CommandGroup(replacing: .undoRedo) {
            Button("Undo") { model.editor?.undo() }.keyboardShortcut("z")
                .disabled(model.editor?.canUndo != true)
            Button("Redo") { model.editor?.redo() }.keyboardShortcut("z", modifiers: [.command, .shift])
                .disabled(model.editor?.canRedo != true)
        }
        #if os(macOS)
            CommandGroup(replacing: .pasteboard) { EditItems(model: model) }
        #else
            // iPadOS sends its own Cut, Copy and Paste to whatever is being used: a field or the canvas.
            CommandGroup(after: .pasteboard) { BoardEditItems(model: model) }
        #endif
        CommandGroup(after: .pasteboard) {
            Button("Find…") { board?.panels.finding.toggle() }.keyboardShortcut("f").disabled(board == nil)
        }
        CommandGroup(replacing: .textFormatting) {
            BoardMenu(board: board) { board in
                let values = SelectionValues(board.editor.selectedItems)
                Group {
                    TextStyleToggles(editor: board.editor, values: values)
                    Menu("Text Style") {
                        TextStyleItems(model: model) { style in board.editor.setTextStyle { $0 = style } }
                    }
                }
                .disabled(values.textStyles.isEmpty)
            }
        }
    }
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
