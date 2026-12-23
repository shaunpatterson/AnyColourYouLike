import AnyColourCore
import SwiftUI

/// The strip of drawing and inserting tools above the canvas.
struct ToolStrip: View {
    let model: AppModel
    @Bindable var controller: CanvasController
    @Binding var panels: BoardPanels

    private var editor: Editor { controller.editor }

    private static let stickers = ["👍", "❤️", "⭐️", "✅", "❌", "❓", "❗️", "💡", "🔥", "🎯", "🚀", "🎉", "👀", "🤔", "😀", "📌"]

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                toolButton("Select", "cursorarrow", .select, key: "v")
                toolButton("Lasso", "lasso", .lasso, key: "q")
                toolButton("Pan", "hand.raised", .hand, key: "h")
                toolButton("Draw", "pencil.tip", .pen, key: "p")
                toolButton("Erase", "eraser", .eraser, key: "e")
                Divider().frame(height: 20)
                shapeMenu
                toolButton("Rectangle", "rectangle", .shape(.rectangle), key: "r")
                toolButton("Ellipse", "circle", .shape(.ellipse), key: "o")
                toolButton("Sticky Note", "note.text", .sticky, key: "s")
                toolButton("Text", "textformat", .text, key: "t")
                toolButton("Line", "line.diagonal", .connector(arrow: false), key: "l")
                toolButton("Arrow", "arrow.up.right", .connector(arrow: true), key: "a")
                insertMenu
                stickerMenu
                Divider().frame(height: 20)
                toolButton("Laser Pointer", "rays", .laser, key: "z")
            }
            .labelStyle(.iconOnly)
            .padding(6)
        }
    }

    private var shapeMenu: some View {
        Menu {
            Button("Shape Library…") { panels.sheet = .shapes }
            Divider()
            ForEach(AnyColourCore.Shape.Kind.allCases.filter { $0 != .custom }, id: \.self) { kind in
                Button(BoardView.name(kind)) { controller.tool = .shape(kind) }
            }
        } label: {
            Label("Shapes", systemImage: "square.on.circle")
        }
        .fixedSize()
        .accessibilityIdentifier("tool-shapes")
    }

    private var insertMenu: some View {
        Menu {
            #if os(iOS)
                Button("Photo", systemImage: "photo") { panels.pickingPhoto = true }
                CameraButtons(panels: $panels)
            #endif
            Button("Image or PDF File", systemImage: "doc") { panels.importing = .media }
            Button("Video File", systemImage: "film") { panels.importing = .video }
            Button("Record Audio", systemImage: "mic") {
                panels.playing = nil
                Task { await model.startRecording() }
            }
            .disabled(model.recording != nil)
            Button("Attach File", systemImage: "paperclip") { panels.importing = .attachment }
            Button("Import Canvas or Excalidraw", systemImage: "square.and.arrow.down") { panels.importing = .drawing }
            Button("Table", systemImage: "tablecells") { model.insertTable() }
            Button("Link", systemImage: "link") { panels.addingLink = true }
            Button("Template…", systemImage: "square.grid.2x2") { panels.sheet = .templates }
            Menu("Link to Board", systemImage: "rectangle.on.rectangle") {
                ForEach(model.boards.filter { $0.id != editor.board.id && $0.deleted == nil }) { info in
                    Button(info.title) { model.insertBoardLink(info) }
                }
            }
        } label: {
            Label("Insert", systemImage: "plus.circle")
        }
        .fixedSize()
        .accessibilityIdentifier("insert")
    }

    private var stickerMenu: some View {
        Menu {
            ForEach(Self.stickers, id: \.self) { sticker in
                Button(sticker) { model.insertSticker(sticker) }
            }
        } label: {
            Label("Stickers", systemImage: "face.smiling")
        }
        .fixedSize()
        .accessibilityIdentifier("stickers")
    }

    private func toolButton(_ title: String, _ icon: String, _ tool: Tool, key: KeyEquivalent) -> some View {
        Button {
            controller.tool = tool
        } label: {
            Label(title, systemImage: icon)
                .frame(width: 28, height: 28)
                .background(controller.tool == tool ? Color.accentColor.opacity(0.25) : .clear)
                .clipShape(RoundedRectangle(cornerRadius: 6))
        }
        .buttonStyle(.plain)
        // Bare letters would swallow typing while text is being edited.
        .keyboardShortcut(controller.editingItem == nil && !panels.finding ? KeyboardShortcut(key, modifiers: []) : nil)
        .help(title)
        .accessibilityIdentifier("tool-\(title)")
    }
}
