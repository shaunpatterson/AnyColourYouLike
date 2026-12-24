import AnyColourCore
import SwiftUI
import UniformTypeIdentifiers

/// Setting things out neatly, and putting a frame around them. In the inspector and in the Arrange menu.
struct TidyItems: MenuContent {
    let editor: Editor

    var entries: [MenuEntry] {
        MenuSection {
            MenuCommand("Tidy Up") { editor.tidyUp() }
                .keyboardShortcut("t", modifiers: [.control, .option])
                .disabled(!editor.canTidy)
                .accessibilityIdentifier("tidyUp")
            MenuCommand("Stack into Columns by Color") { editor.stackByColor() }
                .disabled(!editor.canStackByColor)
                .accessibilityIdentifier("stackByColor")
            MenuCommand("Frame Selection") { editor.frameSelection() }
                .keyboardShortcut("g", modifiers: [.command, .option])
                .disabled(!editor.canFrameSelection)
                .accessibilityIdentifier("frameSelection")
        }
    }
}

/// What can be done with the frames in hand: the selected ones, or those the selected items are in.
private struct FrameActions: MenuContent {
    let model: AppModel
    let editor: Editor

    var entries: [MenuEntry] {
        MenuCommand("Zoom to Frame") { model.zoomToFrames() }
            .accessibilityIdentifier("zoomToFrame")
        MenuCommand("Add Scene from Frame") { editor.addScenesFromFrames() }
            .accessibilityIdentifier("addSceneFromFrame")
    }
}

/// The Frame submenu of the Arrange menu.
struct FrameItems: MenuContent {
    let board: BoardContext

    var entries: [MenuEntry] {
        let editor = board.editor
        let frames = editor.framesInHand
        let selected = editor.selectedItems.filter { $0.isContainer && editor.board.isEditable($0) }
        SubMenu("Frame") {
            MenuCommand("Rename Frame") { board.controller.editingItem = selected.first?.id }
                .disabled(selected.count != 1)
            MenuSection { FrameActions(model: board.model, editor: editor) }.disabled(frames.isEmpty)
            MenuSection { PageStyleItems(editor: editor) }.disabled(selected.isEmpty)
            MenuCommand("Remove Frame and Keep Items") { editor.removeFrames() }.disabled(selected.isEmpty)
        }
    }
}

/// Saving frames as files, each without what is around it.
struct FrameExportItems: MenuContent {
    let board: BoardContext

    var entries: [MenuEntry] {
        MenuSection {
            MenuCommand("Export Frame as PDF…") { board.export(.pdf, of: .frames) }
            MenuCommand("Export Frame as PNG…") { board.export(.png, of: .frames) }
            MenuCommand("Export Frame as Web Page…") { board.exportWebPage(of: .frames) }
        }
        .disabled(board.editor.framesInHand.isEmpty)
    }
}

/// The selected frame in the inspector.
struct FrameSection: View {
    let model: AppModel
    let editor: Editor
    let item: Item

    var body: some View {
        Section("Frame") {
            // A field for each frame, so that what is typed for one never ends up on another.
            FrameTitleField(editor: editor, item: item).id(item.id)
            PagePickers(editor: editor)
            FrameActions(model: model, editor: editor)
            Button("Remove Frame and Keep Items") { editor.removeFrames() }
                .disabled(!editor.board.isEditable(item))
                .accessibilityIdentifier("removeFrame")
        }
    }
}

private struct FrameTitleField: View {
    let editor: Editor
    let item: Item
    @State private var title: String
    @FocusState private var focused: Bool

    init(editor: Editor, item: Item) {
        (self.editor, self.item) = (editor, item)
        _title = State(initialValue: item.text)
    }

    var body: some View {
        TextField("Title", text: $title)
            .focused($focused)
            // Kept once it is typed, so that it is one step to undo.
            .onSubmit { keep() }
            .onChange(of: focused) { if !focused { keep() } }
            .onDisappear { keep() }
            .onChange(of: item.text) { if !focused { title = item.text } }
            .disabled(!editor.board.isEditable(item))
            .accessibilityIdentifier("frameTitle")
    }

    private func keep() {
        if title != item.text { editor.setText(title, of: item.id) }
    }
}
