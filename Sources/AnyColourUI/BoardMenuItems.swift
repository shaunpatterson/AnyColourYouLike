import AnyColourCore
import SwiftUI
import UniformTypeIdentifiers

/// Changing what is selected. The clipboard commands also serve text fields, so they work without a board.
struct EditItems: MenuContent {
    #if os(macOS)
        private static let others = CommandKey.Rule.changeable
    #else
        /// iPadOS has its own Delete and Select All in the menu bar.
        private static let others = CommandKey.Rule.fixed
    #endif

    let model: AppModel

    var entries: [MenuEntry] {
        MenuSection {
            MenuCommand("Cut") { model.run(.cut) }.keyboardShortcut("x").keyRule(.fixed)
            MenuCommand("Copy") { model.run(.copy) }.keyboardShortcut("c").keyRule(.fixed)
            MenuCommand("Paste") { model.run(.paste) }.keyboardShortcut("v").keyRule(.fixed)
            PasteNotesItem(model: model)
            MenuCommand("Delete") { TextFieldCommand.delete.run { model.editor?.delete() } }.destructive()
                .keyRule(Self.others)
            MenuCommand("Select All") { TextFieldCommand.selectAll.run { model.editor?.selectAll() } }
                .keyboardShortcut("a")
                .keyRule(Self.others)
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
            SubMenu("Copy As") {
                MenuCommand("Image") { Task { await model.copyAsImage(to: GeneralPasteboard()) } }
                    .keyboardShortcut("c", modifiers: [.command, .shift])
                    .disabled(nothingSelected)
                MenuCommand("Mermaid") { Task { await model.copyAsMermaid(to: GeneralPasteboard()) } }
            }
            MenuCommand("Edit Sequence Diagram…") {
                if let frame = model.editor?.selectedSequence { model.controller?.askForSequence(in: frame.id) }
            }
            .disabled(model.editor?.selectedSequence == nil)
            .accessibilityIdentifier("editSequenceCommand")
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
            MenuCommand("Export PDF…") { board.export(.pdf, of: .board) }
            MenuCommand("Export PNG…") { board.export(.png, of: .board) }
            MenuCommand("Export Web Page…") { board.exportWebPage(of: .board) }
                .accessibilityIdentifier("exportWebPage")
            MenuCommand("Export SVG…") { board.export(.svg, of: .board) }
            MenuCommand("Export JSON Canvas…") { board.export(.jsonCanvas, of: .board) }
            MenuCommand("Export Outline as Markdown…") { board.export(.markdown, of: .board) }
        }
        MenuSection {
            MenuCommand("Export Selection as PDF…") { board.export(.pdf, of: .selection) }
            MenuCommand("Export Selection as PNG…") { board.export(.png, of: .selection) }
            MenuCommand("Export Selection as Web Page…") { board.exportWebPage(of: .selection) }
        }
        .disabled(board.editor.selection.isEmpty)
        FrameExportItems(board: board)
        AnnotatedPDFItems(board: board)
        MenuCommand("Send a Copy…") { Task { board.panels.sending = await model.copyForSharing() } }
    }
}

struct PrintButton: MenuContent {
    let board: BoardContext

    var entries: [MenuEntry] {
        MenuCommand("Print…") { board.panels.sheet = .print }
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
        MenuCommand("Import Canvas, Excalidraw or Mermaid…", systemImage: "square.and.arrow.down") {
            board.panels.importing = .drawing
        }
        MenuCommand("Table", systemImage: "tablecells") { model.insertTable() }
        MenuCommand("Graph…", systemImage: "chart.xyaxis.line") { board.controller.askForGraph() }
            .accessibilityIdentifier("insertGraph")
        MenuCommand("Knowledge Map…", systemImage: "point.3.connected.trianglepath.dotted") {
            board.controller.askForMap()
        }
        .accessibilityIdentifier("insertMap")
        MenuCommand("Sequence Diagram…", systemImage: "arrow.left.arrow.right") { board.controller.askForSequence() }
            .accessibilityIdentifier("insertSequence")
        MenuCommand("Insert Date", systemImage: "calendar") { model.insertDate() }
            .accessibilityIdentifier("insertDate")
        MenuCommand("Insert Time", systemImage: "clock") { model.insertTime() }
            .accessibilityIdentifier("insertTime")
        MenuCommand("Link…", systemImage: "link") { board.panels.addingLink = true }
        PageItems(board: board)
        MenuCommand("Template…", systemImage: "square.grid.2x2") { board.panels.sheet = .templates }
        SubMenu("Link to Board", systemImage: "rectangle.on.rectangle") {
            for info in model.boards where !model.isOpen(info.id) && info.deleted == nil {
                MenuCommand(info.title) { model.insertBoardLink(info) }.keyRule(.never)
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
        MenuSection {
            MenuCommand("Shape Library…") { board.panels.sheet = .shapes }
            MyShapeItems(board: board)
        }
        for kind in AnyColourCore.Shape.Kind.allCases where kind != .custom {
            MenuCommand(kind.name) { board.choose(.shape(kind)) }
                // Some are tools as well.
                .named("Shapes: \(kind.name)")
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
