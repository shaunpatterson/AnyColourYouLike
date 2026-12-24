import AnyColourCore
import SwiftUI
import UniformTypeIdentifiers

/// Changing what is selected. The clipboard commands also serve text fields, so they work without a board.
struct EditItems: View {
    let model: AppModel

    var body: some View {
        Section {
            Button("Cut") { model.run(.cut) }.keyboardShortcut("x")
            Button("Copy") { model.run(.copy) }.keyboardShortcut("c")
            Button("Paste") { model.run(.paste) }.keyboardShortcut("v")
            Button("Delete", role: .destructive) { TextFieldCommand.delete.run { model.editor?.delete() } }
            Button("Select All") { TextFieldCommand.selectAll.run { model.editor?.selectAll() } }
                .keyboardShortcut("a")
        }
        BoardEditItems(model: model)
    }
}

/// The editing commands no text field has.
struct BoardEditItems: View {
    let model: AppModel

    private var nothingSelected: Bool { model.editor?.selection.isEmpty ?? true }

    var body: some View {
        Section {
            Button("Copy as Image") { model.copyAsImage(to: GeneralPasteboard()) }
                .keyboardShortcut("c", modifiers: [.command, .shift])
                .disabled(nothingSelected)
            Button("Duplicate") { model.editor?.duplicate() }.keyboardShortcut("d")
                .disabled(nothingSelected)
            NeatenButton(controller: model.controller)
        }
    }
}

struct ExportItems: View {
    let board: BoardContext

    private var model: AppModel { board.model }

    var body: some View {
        Section {
            Button("Export PDF…") { board.export(.pdf, model.exportPDF()) }
            Button("Export PNG…") { board.export(.png, model.exportPNG()) }
            Button("Export SVG…") { Task { board.export(.svg, await model.exportSVG()) } }
            Button("Export JSON Canvas…") { board.export(.jsonCanvas, model.exportJSONCanvas()) }
        }
        Section {
            Button("Export Selection as PDF…") { board.export(.pdf, model.selectionPDF()) }
            Button("Export Selection as PNG…") { board.export(.png, model.selectionPNG()) }
        }
        .disabled(board.editor.selection.isEmpty)
        AnnotatedPDFItems(board: board)
        Button("Send a Copy…") { Task { board.panels.sending = await model.copyForSharing() } }
    }
}

struct PrintButton: View {
    let model: AppModel

    var body: some View {
        Button("Print…") {
            if let editor = model.editor, let data = model.exportPDF() {
                Printing.present(data, named: editor.board.title)
            }
        }
        .keyboardShortcut("p")
        .accessibilityIdentifier("print")
    }
}

/// Scenes, presenting and the timer.
struct PresentItems: View {
    let board: BoardContext

    var body: some View {
        Section {
            Button("Scenes…") { board.panels.sheet = .scenes }.accessibilityIdentifier("scenes")
            Button("Present Scenes") { board.model.present(0) }
                .keyboardShortcut(.return, modifiers: [.command, .shift])
            Menu("Timer") {
                ForEach([1, 3, 5, 10, 15, 30], id: \.self) { minutes in
                    Button("\(minutes) min") { board.model.startTimer(minutes: Double(minutes)) }
                }
                Button("Stop Timer") { board.model.stopTimer() }.disabled(board.model.timerEnd == nil)
            }
        }
        Button("Version History…") { board.panels.sheet = .history }
        if let info = board.model.openInfo { LockItems(model: board.model, info: info) }
    }
}

struct InsertItems: View {
    let board: BoardContext

    private var model: AppModel { board.model }

    var body: some View {
        #if os(iOS)
            Button("Photo…", systemImage: "photo") { board.panels.pickingPhoto = true }
            CameraButtons(panels: board.panels)
        #endif
        Button("Image or PDF File…", systemImage: "doc") { board.panels.importing = .media }
        CreateImageButton(board: board)
        Button("Video File…", systemImage: "film") { board.panels.importing = .video }
        Button("Record Audio", systemImage: "mic") {
            Task { await model.startRecording() }
        }
        .disabled(model.recording != nil)
        Button("Attach File…", systemImage: "paperclip") { board.panels.importing = .attachment }
        Button("Import Canvas or Excalidraw…", systemImage: "square.and.arrow.down") {
            board.panels.importing = .drawing
        }
        Button("Table", systemImage: "tablecells") { model.insertTable() }
        Button("Link…", systemImage: "link") { board.panels.addingLink = true }
        Button("Template…", systemImage: "square.grid.2x2") { board.panels.sheet = .templates }
        Menu("Link to Board", systemImage: "rectangle.on.rectangle") {
            ForEach(model.boards.filter { !model.isOpen($0.id) && $0.deleted == nil }) { info in
                Button(info.title) { model.insertBoardLink(info) }
            }
        }
    }
}

struct StickerItems: View {
    let model: AppModel

    private static let stickers = ["👍", "❤️", "⭐️", "✅", "❌", "❓", "❗️", "💡", "🔥", "🎯", "🚀", "🎉", "👀", "🤔", "😀", "📌"]

    var body: some View {
        ForEach(Self.stickers, id: \.self) { sticker in
            Button(sticker) { model.insertSticker(sticker) }
        }
    }
}

struct ShapeItems: View {
    let board: BoardContext

    var body: some View {
        Button("Shape Library…") { board.panels.sheet = .shapes }
        Divider()
        ForEach(AnyColourCore.Shape.Kind.allCases.filter { $0 != .custom }, id: \.self) { kind in
            let tool = Tool.shape(kind)
            Toggle(
                BoardView.name(kind),
                isOn: Binding(get: { board.controller.tool == tool }, set: { _ in board.choose(tool) }))
        }
    }
}

struct ZoomItems: View {
    let model: AppModel

    var body: some View {
        Button("Zoom In") { model.zoom(by: 1.25) }.keyboardShortcut("+")
        Button("Zoom Out") { model.zoom(by: 0.8) }.keyboardShortcut("-")
        Button("Actual Size") { model.zoom(by: 1 / (model.controller?.viewport.zoom ?? 1)) }.keyboardShortcut("0")
        Button("Zoom to Fit") { model.zoomToFit() }.keyboardShortcut("9")
        Button("Zoom to Selection") { model.zoomToSelection() }.keyboardShortcut("8")
            .disabled(model.editor?.selection.isEmpty ?? true)
    }
}
