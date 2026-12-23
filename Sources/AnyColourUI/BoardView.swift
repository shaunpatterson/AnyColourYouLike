import AnyColourCanvas
import AnyColourCore
#if os(iOS)
    import PhotosUI
#endif
import SwiftUI
import UniformTypeIdentifiers

/// Bytes handed to the system save panel.
struct ExportedFile: FileDocument {
    static var readableContentTypes: [UTType] { [.pdf, .png] }
    var data: Data

    init(data: Data) { self.data = data }

    init(configuration: ReadConfiguration) {
        data = configuration.file.regularFileContents ?? Data()
    }

    func fileWrapper(configuration _: WriteConfiguration) -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}

struct BoardView: View {
    let model: AppModel
    @Bindable var controller: CanvasController
    @AppStorage("fingerDraws") private var fingerDraws = true
    #if os(iOS)
        @State private var photo: PhotosPickerItem?
    #endif
    @State private var pickingPhoto = false
    @State private var importingFile = false
    @State private var exporting: ExportedFile?
    @State private var exportType = UTType.pdf
    @State private var addingLink = false
    @State private var address = ""
    @State private var showingScenes = false
    @State private var showingInspector = false

    private var editor: Editor { controller.editor }

    var body: some View {
        VStack(spacing: 0) {
            toolStrip
            Divider()
            CanvasView(model: model, controller: controller, fingerDraws: fingerDraws)
                .overlay(alignment: .topLeading) { textEditor }
                .overlay(alignment: .bottomTrailing) { zoomMenu }
        }
        .navigationTitle(editor.board.title)
        #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
        #endif
        .toolbar { toolbar }
        .inspector(isPresented: $showingInspector) {
            InspectorView(controller: controller, fingerDraws: $fingerDraws)
        }
        .sheet(isPresented: $showingScenes) { ScenesView(model: model, editor: editor) }
        .modifier(photoPicking)
        .fileImporter(isPresented: $importingFile, allowedContentTypes: [.image, .pdf]) { result in
            guard case .success(let url) = result else { return }
            let scoped = url.startAccessingSecurityScopedResource()
            defer { if scoped { url.stopAccessingSecurityScopedResource() } }
            guard let data = try? Data(contentsOf: url) else { return }
            Task { await model.insertFile(data) }
        }
        .fileExporter(
            isPresented: Binding(get: { exporting != nil }, set: { if !$0 { exporting = nil } }),
            document: exporting, contentType: exportType, defaultFilename: editor.board.title
        ) { _ in exporting = nil }
        .alert("Add Link", isPresented: $addingLink) {
            TextField("Web address", text: $address)
            Button("Add") { model.insertLink(address) }
            Button("Cancel", role: .cancel) {}
        }
    }

    private var photoPicking: some ViewModifier {
        #if os(iOS)
            PhotoPicking(model: model, isPresented: $pickingPhoto, photo: $photo)
        #else
            EmptyModifier()
        #endif
    }

    private var toolStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                toolButton("Select", "cursorarrow", .select, key: "v")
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
            }
            .labelStyle(.iconOnly)
            .padding(6)
        }
    }

    private var shapeMenu: some View {
        Menu {
            ForEach(AnyColourCore.Shape.Kind.allCases.filter { $0 != .custom }, id: \.self) { kind in
                Button(Self.name(kind)) { controller.tool = .shape(kind) }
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
                Button("Photo", systemImage: "photo") { pickingPhoto = true }
            #endif
            Button("Image or PDF File", systemImage: "doc") { importingFile = true }
            Button("Table", systemImage: "tablecells") { model.insertTable() }
            Button("Link", systemImage: "link") {
                address = ""
                addingLink = true
            }
        } label: {
            Label("Insert", systemImage: "plus.circle")
        }
        .fixedSize()
        .accessibilityIdentifier("insert")
    }

    static func name(_ kind: AnyColourCore.Shape.Kind) -> String {
        kind.rawValue.reduce(into: "") { result, c in
            if c.isUppercase { result += " " }
            result.append(result.isEmpty ? Character(c.uppercased()) : c)
        }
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
        .keyboardShortcut(controller.editingItem == nil ? KeyboardShortcut(key, modifiers: []) : nil)
        .help(title)
        .accessibilityIdentifier("tool-\(title)")
    }

    @ToolbarContentBuilder private var toolbar: some ToolbarContent {
        ToolbarItemGroup {
            Button("Undo", systemImage: "arrow.uturn.backward") { editor.undo() }
                .keyboardShortcut("z")
                .disabled(!editor.canUndo)
                .accessibilityIdentifier("undo")
            Button("Redo", systemImage: "arrow.uturn.forward") { editor.redo() }
                .keyboardShortcut("z", modifiers: [.command, .shift])
                .disabled(!editor.canRedo)
                .accessibilityIdentifier("redo")
            Menu("Edit", systemImage: "scissors") {
                Button("Cut") { editor.cut() }.keyboardShortcut("x")
                Button("Copy") { editor.copy() }.keyboardShortcut("c")
                Button("Paste") { editor.paste() }.keyboardShortcut("v")
                Button("Duplicate") { editor.duplicate() }.keyboardShortcut("d")
                Button("Delete", role: .destructive) { editor.delete() }
                Button("Select All") { editor.selectAll() }.keyboardShortcut("a")
            }
            .accessibilityIdentifier("edit")
            Button("Format", systemImage: "paintbrush") { showingInspector.toggle() }
                .accessibilityIdentifier("format")
            Button("Scenes", systemImage: "rectangle.stack") { showingScenes = true }
                .accessibilityIdentifier("scenes")
            Menu("Export", systemImage: "square.and.arrow.up") {
                Button("Export PDF") { export(.pdf, model.exportPDF()) }
                Button("Export PNG") { export(.png, model.exportPNG()) }
                Button("Print") {
                    if let data = model.exportPDF() { Printing.present(data, named: editor.board.title) }
                }
                .keyboardShortcut("p")
            }
            .accessibilityIdentifier("export")
        }
    }

    private func export(_ type: UTType, _ data: Data?) {
        exportType = type
        exporting = data.map(ExportedFile.init)
    }

    private var zoomMenu: some View {
        Menu("\(Int((controller.viewport.zoom * 100).rounded()))%") {
            Button("Zoom In") { model.zoom(by: 1.25) }.keyboardShortcut("+")
            Button("Zoom Out") { model.zoom(by: 0.8) }.keyboardShortcut("-")
            Button("Actual Size") { model.zoom(by: 1 / controller.viewport.zoom) }.keyboardShortcut("0")
            Button("Zoom to Fit") { model.zoomToFit() }.keyboardShortcut("9")
        }
        .fixedSize()
        .padding(8)
        .accessibilityIdentifier("zoom")
    }

    /// A field placed over the item being edited.
    @ViewBuilder private var textEditor: some View {
        if let id = controller.editingItem, let item = editor.item(id) {
            TextEditorOverlay(controller: controller, item: item)
                .id(id)
        }
    }
}

#if os(iOS)
    private struct PhotoPicking: ViewModifier {
        let model: AppModel
        @Binding var isPresented: Bool
        @Binding var photo: PhotosPickerItem?

        func body(content: Content) -> some View {
            content
                .photosPicker(isPresented: $isPresented, selection: $photo, matching: .images)
                .onChange(of: photo) { _, item in
                    guard let item else { return }
                    Task {
                        if let data = try? await item.loadTransferable(type: Data.self) { await model.insertFile(data) }
                        photo = nil
                    }
                }
        }
    }
#endif

private struct TextEditorOverlay: View {
    let controller: CanvasController
    let item: Item
    @State private var text = ""
    @State private var cell = 0
    @FocusState private var focused: Bool

    var body: some View {
        let frame = item.frame
        let origin = controller.viewport.toView(Point(x: frame.x, y: frame.y))
        let zoom = controller.viewport.zoom
        VStack(alignment: .leading, spacing: 4) {
            if case .table(let table) = item.content {
                Picker("Cell", selection: $cell) {
                    ForEach(table.cells.indices, id: \.self) { i in
                        Text("Row \(i / table.columns + 1), column \(i % table.columns + 1)").tag(i)
                    }
                }
                .onChange(of: cell) { text = table.cells[cell] }
            }
            TextField("Text", text: $text, axis: .vertical)
                .textFieldStyle(.roundedBorder)
                .focused($focused)
                .accessibilityIdentifier("textEditor")
                .onChange(of: text) { controller.editor.setText(text, of: item.id, cell: cell) }
            Button("Done") { controller.editingItem = nil }
                .accessibilityIdentifier("textDone")
        }
        .frame(width: max(180, frame.width * zoom))
        .offset(x: origin.x, y: origin.y)
        .onAppear {
            if case .table(let table) = item.content {
                text = table.cells.first ?? ""
            } else if case .link(let link) = item.content {
                text = link.title
            } else {
                text = item.text
            }
            focused = true
            controller.editor.beginTransaction()
        }
        .onDisappear { controller.editor.endTransaction() }
    }
}
