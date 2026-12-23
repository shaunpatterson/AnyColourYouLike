import AnyColourCore
import SwiftUI
import UniformTypeIdentifiers

/// The navigation bar: undo, editing, panels, facilitation and export.
struct BoardToolbar: ToolbarContent {
    let model: AppModel
    let editor: Editor
    let assistant: AssistantSession
    @Binding var panels: BoardPanels

    var body: some ToolbarContent {
        ToolbarItemGroup {
            Button("Undo", systemImage: "arrow.uturn.backward") { editor.undo() }
                .keyboardShortcut("z")
                .disabled(!editor.canUndo)
                .accessibilityIdentifier("undo")
            Button("Redo", systemImage: "arrow.uturn.forward") { editor.redo() }
                .keyboardShortcut("z", modifiers: [.command, .shift])
                .disabled(!editor.canRedo)
                .accessibilityIdentifier("redo")
            editMenu
            Button("Format", systemImage: "paintbrush") { panels.inspector.toggle() }
                .accessibilityIdentifier("format")
            Button("Find", systemImage: "magnifyingglass") { panels.finding.toggle() }
                .keyboardShortcut("f")
                .accessibilityIdentifier("find")
            AssistantMenu(model: model, editor: editor, session: assistant)
            sessionMenu
            CollaborationMenu(model: model)
            exportMenu
        }
    }

    private var editMenu: some View {
        Menu("Edit", systemImage: "scissors") {
            Button("Cut") { model.run(.cut) }.keyboardShortcut("x")
            Button("Copy") { model.run(.copy) }.keyboardShortcut("c")
            Button("Paste") { model.run(.paste) }.keyboardShortcut("v")
            Button("Copy as Image") { model.copyAsImage(to: GeneralPasteboard()) }
                .keyboardShortcut("c", modifiers: [.command, .shift])
                .disabled(editor.selection.isEmpty)
            Button("Duplicate") { editor.duplicate() }.keyboardShortcut("d")
            Button("Delete", role: .destructive) { editor.delete() }
            Button("Select All") { editor.selectAll() }.keyboardShortcut("a")
        }
        .accessibilityIdentifier("edit")
    }

    /// Scenes, presenting and the timer.
    private var sessionMenu: some View {
        Menu("Present", systemImage: "rectangle.stack") {
            Button("Scenes…") { panels.sheet = .scenes }.accessibilityIdentifier("scenes")
            Button("Version History…") { panels.sheet = .history }
            Button("Present Scenes") { model.present(0) }.keyboardShortcut(.return, modifiers: [.command, .shift])
            Menu("Timer") {
                ForEach([1, 3, 5, 10, 15, 30], id: \.self) { minutes in
                    Button("\(minutes) min") { model.startTimer(minutes: Double(minutes)) }
                }
                Button("Stop Timer") { model.stopTimer() }
            }
        }
        .accessibilityIdentifier("session")
    }

    private var exportMenu: some View {
        Menu("Export", systemImage: "square.and.arrow.up") {
            Button("Export PDF") { export(.pdf, model.exportPDF()) }
            Button("Export PNG") { export(.png, model.exportPNG()) }
            Button("Export SVG") {
                Task { export(.svg, await model.exportSVG()) }
            }
            Button("Export JSON Canvas") { export(.jsonCanvas, model.exportJSONCanvas()) }
            Button("Export Selection as PDF") { export(.pdf, model.selectionPDF()) }
                .disabled(editor.selection.isEmpty)
            Button("Export Selection as PNG") { export(.png, model.selectionPNG()) }
                .disabled(editor.selection.isEmpty)
            Button("Print") {
                if let data = model.exportPDF() { Printing.present(data, named: editor.board.title) }
            }
            .keyboardShortcut("p")
            Button("Send a Copy") {
                Task { panels.sending = await model.copyForSharing() }
            }
        }
        .accessibilityIdentifier("export")
    }

    private func export(_ type: UTType, _ data: Data?) {
        panels.exportType = type
        panels.exporting = data.map(ExportedFile.init)
    }
}
