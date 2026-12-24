import AnyColourCore
import SwiftUI
import UniformTypeIdentifiers

/// Changing what is selected. The clipboard commands also serve text fields, so they work without a board.
struct EditItems: MenuContent {
    let model: AppModel

    var entries: [MenuEntry] {
        MenuSection {
            MenuCommand("Cut") { model.run(.cut) }.keyboardShortcut("x")
            MenuCommand("Copy") { model.run(.copy) }.keyboardShortcut("c")
            MenuCommand("Paste") { model.run(.paste) }.keyboardShortcut("v")
            MenuCommand("Delete") { TextFieldCommand.delete.run { model.editor?.delete() } }.destructive()
            MenuCommand("Select All") { TextFieldCommand.selectAll.run { model.editor?.selectAll() } }
                .keyboardShortcut("a")
        }
        BoardEditItems(model: model)
    }
}

/// The editing commands no text field has.
struct BoardEditItems: MenuContent {
    let model: AppModel

    private var nothingSelected: Bool { model.editor?.selection.isEmpty ?? true }

    var entries: [MenuEntry] {
        MenuSection {
            MenuCommand("Copy as Image") { model.copyAsImage(to: GeneralPasteboard()) }
                .keyboardShortcut("c", modifiers: [.command, .shift])
                .disabled(nothingSelected)
            MenuCommand("Duplicate") { model.editor?.duplicate() }.keyboardShortcut("d")
                .disabled(nothingSelected)
            NeatenButton(controller: model.controller)
        }
    }
}

struct ExportItems: MenuContent {
    let board: BoardContext

    private var model: AppModel { board.model }

    var entries: [MenuEntry] {
        MenuSection {
            MenuCommand("Export PDF…") { board.export(.pdf, model.exportPDF()) }
            MenuCommand("Export PNG…") { board.export(.png, model.exportPNG()) }
            MenuCommand("Export SVG…") { Task { board.export(.svg, await model.exportSVG()) } }
            MenuCommand("Export JSON Canvas…") { board.export(.jsonCanvas, model.exportJSONCanvas()) }
        }
        MenuSection {
            MenuCommand("Export Selection as PDF…") { board.export(.pdf, model.selectionPDF()) }
            MenuCommand("Export Selection as PNG…") { board.export(.png, model.selectionPNG()) }
        }
        .disabled(board.editor.selection.isEmpty)
        FrameExportItems(board: board)
        AnnotatedPDFItems(board: board)
        MenuCommand("Send a Copy…") { Task { board.panels.sending = await model.copyForSharing() } }
    }
}

struct PrintButton: MenuContent {
    let model: AppModel

    var entries: [MenuEntry] {
        MenuCommand("Print…") {
            if let editor = model.editor, let data = model.exportPDF() {
                Printing.present(data, named: editor.board.title)
            }
        }
        .keyboardShortcut("p")
        .accessibilityIdentifier("print")
    }
}

/// Scenes, presenting and the timer.
struct PresentItems: MenuContent {
    let board: BoardContext

    var entries: [MenuEntry] {
        MenuSection {
            MenuCommand("Scenes…") { board.panels.sheet = .scenes }.accessibilityIdentifier("scenes")
            MenuCommand("Present Scenes") { board.model.present(0) }
                .keyboardShortcut(.return, modifiers: [.command, .shift])
            AudienceItem(model: board.model)
            SubMenu("Timer") {
                for minutes in [1, 3, 5, 10, 15, 30] {
                    MenuCommand("\(minutes) min") { board.model.startTimer(minutes: Double(minutes)) }
                }
                MenuCommand("Stop Timer") { board.model.stopTimer() }.disabled(board.model.timerEnd == nil)
            }
        }
        MenuCommand("Version History…") { board.panels.sheet = .history }
        if let info = board.model.openInfo { LockItems(model: board.model, info: info) }
    }
}

struct InsertItems: MenuContent {
    let board: BoardContext

    private var model: AppModel { board.model }

    var entries: [MenuEntry] {
        #if os(iOS)
            MenuCommand("Photo…", systemImage: "photo") { board.panels.pickingPhoto = true }
            CameraButtons(panels: board.panels)
        #endif
        MenuCommand("Image or PDF File…", systemImage: "doc") { board.panels.importing = .media }
        CreateImageButton(board: board)
        MenuCommand("Video File…", systemImage: "film") { board.panels.importing = .video }
        MenuCommand("Record Audio", systemImage: "mic") {
            Task { await model.startRecording() }
        }
        .disabled(model.recording != nil)
        MenuCommand("Attach File…", systemImage: "paperclip") { board.panels.importing = .attachment }
        MenuCommand("Import Canvas or Excalidraw…", systemImage: "square.and.arrow.down") {
            board.panels.importing = .drawing
        }
        MenuCommand("Table", systemImage: "tablecells") { model.insertTable() }
        MenuCommand("Insert Date", systemImage: "calendar") { model.insertDate() }
            .accessibilityIdentifier("insertDate")
        MenuCommand("Insert Time", systemImage: "clock") { model.insertTime() }
            .accessibilityIdentifier("insertTime")
        MenuCommand("Link…", systemImage: "link") { board.panels.addingLink = true }
        MenuCommand("Template…", systemImage: "square.grid.2x2") { board.panels.sheet = .templates }
        SubMenu("Link to Board", systemImage: "rectangle.on.rectangle") {
            for info in model.boards where !model.isOpen(info.id) && info.deleted == nil {
                MenuCommand(info.title) { model.insertBoardLink(info) }
            }
        }
    }
}

struct StickerItems: MenuContent {
    let model: AppModel

    private static let stickers = ["👍", "❤️", "⭐️", "✅", "❌", "❓", "❗️", "💡", "🔥", "🎯", "🚀", "🎉", "👀", "🤔", "😀", "📌"]

    var entries: [MenuEntry] {
        for sticker in Self.stickers {
            MenuCommand(sticker) { model.insertSticker(sticker) }
        }
    }
}

struct ShapeItems: MenuContent {
    let board: BoardContext

    var entries: [MenuEntry] {
        MenuSection { MenuCommand("Shape Library…") { board.panels.sheet = .shapes } }
        for kind in AnyColourCore.Shape.Kind.allCases where kind != .custom {
            MenuCommand(BoardView.name(kind)) { board.choose(.shape(kind)) }
                .ticked(board.controller.tool == .shape(kind))
        }
    }
}

struct ZoomItems: MenuContent {
    let model: AppModel

    var entries: [MenuEntry] {
        MenuCommand("Zoom In") { model.zoom(by: 1.25) }.keyboardShortcut("+")
        MenuCommand("Zoom Out") { model.zoom(by: 0.8) }.keyboardShortcut("-")
        MenuCommand("Actual Size") { model.zoom(by: 1 / (model.controller?.viewport.zoom ?? 1)) }.keyboardShortcut("0")
        MenuCommand("Zoom to Fit") { model.zoomToFit() }.keyboardShortcut("9")
        MenuCommand("Zoom to Selection") { model.zoomToSelection() }.keyboardShortcut("8")
            .disabled(model.editor?.selection.isEmpty ?? true)
    }
}
