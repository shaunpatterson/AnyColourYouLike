import AnyColourCanvas
import AnyColourCore
import QuickLook
import SwiftUI
import UniformTypeIdentifiers

/// Which panel is open over the board.
enum BoardSheet: String, Identifiable {
    case scenes, templates, shapes, history, print, webPage, keys
    var id: String { rawValue }
}

/// What is open over or beside the board.
///
/// A shared object rather than view state: the menu bar changes it too, and SwiftUI crashes when one window's
/// view state is written through a binding held by another part of the app.
@MainActor
@Observable
final class BoardPanels {
    var sheet: BoardSheet?
    /// What to print once the sheet that chose it is gone, because the system's panel cannot open while it closes.
    var printing: PrintSession?
    /// The page the sheet is about, and what was chosen for it once that is gone.
    var webPage: WebPageSession?
    /// The list of keyboard shortcuts, while the sheet shows it.
    var keys: KeysSession?
    var importing: FileImport?
    var exporting: ExportedFile?
    var exportType = UTType.pdf
    var sending: URL?
    var pickingPhoto = false
    var capturing: CameraCapture?
    var addingLink = false
    var creatingImage: ImageRequest?
    /// Asking for the address the selected words should link to.
    var linkingText = false
    /// What is to be kept as a shape, while its name is asked for.
    var namingShape: NewShape?
    var collaboration: CollaborationSheet?
    var inspector = false
    var finding = false
    var findingTool = false
    /// The board as a list, while that is open.
    var outline: OutlineSession?
    /// What a row of the outline is being chosen for.
    var choosing: OutlineChoice?
    /// Goes up to hand the keys to the canvas.
    var canvasFocus = 0

    /// Asks where to put a file.
    func save(_ file: ExportedFile, as type: UTType) { (exportType, exporting) = (type, file) }
}

/// Whether the canvas should have the keys.
struct CanvasFocus: Equatable {
    var isTyping = false
    /// Whether the outline has them.
    var isInOutline = false
    /// Goes up each time it is asked to take them.
    var asked = 0
}

/// Which system file picker is open.
enum FileImport {
    case media, video, attachment, drawing

    var types: [UTType] {
        switch self {
        case .media: [.image, .pdf]
        case .video: [.movie]
        case .attachment: [.item]
        case .drawing: [.jsonCanvas, .excalidraw, .json, .mermaid]
        }
    }
}

struct BoardView: View {
    let model: AppModel
    @Bindable var controller: CanvasController
    @AppStorage(DrawingSettings.fingerDrawsKey) private var fingerDraws = DrawingSettings.fingerDrawsAtFirst
    @State private var panels: BoardPanels
    @State private var assistant = AssistantSession()
    @State private var address = ""
    @State private var preview: URL?

    var editor: Editor { controller.editor }

    /// With nothing open but what is in `panels`.
    init(model: AppModel, controller: CanvasController, panels: BoardPanels) {
        self.model = model
        _controller = Bindable(controller)
        _panels = State(initialValue: panels)
    }

    private var context: BoardContext {
        BoardContext(model: model, controller: controller, assistant: assistant, panels: panels)
    }

    var body: some View {
        VStack(spacing: 0) {
            AudienceBar(model: model)
            if model.presenting == nil, !controller.isReading {
                ToolStrip(board: context)
                Divider()
            }
            HStack(spacing: 0) {
                OutlineColumn(board: context)
                canvas
            }
        }
        .navigationTitle(editor.title)
        #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
        #endif
        .toolbar { BoardToolbar(board: context) }
        .focusedSceneValue(\.board, context)
        .modifier(AssistantPresentation(model: model, session: assistant))
        .modifier(CollaborationPresentation(model: model, sheet: $panels.collaboration))
        .modifier(OutlinePresentation(board: context))
        .inspector(isPresented: $panels.inspector) {
            // SwiftUI would keep a hidden inspector up to date too, for every step of a drag.
            if panels.inspector {
                InspectorView(model: model, controller: controller, fingerDraws: $fingerDraws)
            }
        }
        .sheet(item: $panels.sheet, onDismiss: context.sheetClosed) { sheet in
            switch sheet {
            case .scenes: ScenesView(model: model, editor: editor)
            case .templates: TemplateGallery(model: model)
            case .shapes: ShapeLibrarySheet(model: model, editor: editor)
            case .history: HistoryView(model: model)
            case .print: PrintView(model: model, editor: editor) { panels.printing = $0 }
            case .webPage: if let page = panels.webPage { WebPageSheet(session: page) }
            case .keys: if let keys = panels.keys { KeysView(session: keys) }
            }
        }
        .sheet(item: $controller.dueRequest) { DueDateSheet(controller: controller, request: $0) }
        .sheet(item: $controller.graphRequest) { GraphSheet(model: model, controller: controller, request: $0) }
        .sheet(item: $controller.mapRequest) { MapSheet(model: model, controller: controller, request: $0) }
        .sheet(item: $controller.sequenceRequest) {
            SequenceSheet(model: model, controller: controller, request: $0)
        }
        .modifier(PDFPageChoosing(model: model))
        .modifier(CoverQuestionPresentation(question: model.coverQuestion))
        .modifier(ShapeNaming(model: model, panels: panels))
        .modifier(photoPicking)
        .modifier(cameraCapturing)
        .fileImporter(
            isPresented: presence(\.importing), allowedContentTypes: (panels.importing ?? .media).types
        ) { result in
            if case .success(let url) = result { take(url) }
        }
        .fileExporter(
            isPresented: presence(\.exporting), document: panels.exporting, contentType: panels.exportType,
            defaultFilename: editor.title
        ) { result in
            if case .success = result { model.work.note(panels.exporting?.notes ?? []) }
            panels.exporting = nil
        }
        .alert("Add Link", isPresented: $panels.addingLink) {
            TextField("Web address", text: $address)
            Button("Add") {
                model.insertLink(address)
                address = ""
            }
            Button("Cancel", role: .cancel) {}
        }
        .quickLookPreview($preview)
        .modifier(ImageCreation(model: model, request: $panels.creatingImage))
        .fileMover(isPresented: presence(\.sending), file: panels.sending) { _ in
            model.scratch.removeOutgoing()
        } onCancellation: {
            model.scratch.removeOutgoing()
        }
        .onChange(of: controller.activatedItem) { open(controller.activatedItem) }
    }

    private var canvas: some View {
        CanvasView(
            model: model, controller: controller, fingerDraws: fingerDraws,
            focus: CanvasFocus(
                isTyping: controller.editingItem != nil,
                isInOutline: panels.outline.map { $0.hasKeys || $0.renaming != nil } == true,
                asked: panels.canvasFocus)
        )
        .overlay { WebPageLayer(model: model, controller: controller) }
        .overlay { SelectionBar(model: model, controller: controller) }
        .overlay(alignment: .topLeading) { textEditor }
        .overlay { ConnectedItemPicker(controller: controller) }
        .overlay(alignment: .init(horizontal: .center, vertical: GeometryBar.edge)) {
            GeometryBar(model: model, controller: controller)
            PictureScaleBar(model: model, controller: controller)
        }
        .overlay(alignment: .top) {
            if panels.finding { FindBar(model: model, editor: editor) { panels.finding = false } }
        }
        .overlay(alignment: .top) { if panels.findingTool { ToolFinder(board: context, query: "") } }
        .modifier(EdgeControls(model: model, controller: controller))
        .background { StarterWatch(controller: controller) }
        .background { SpotlightWatch(controller: controller) }
        .overlay(alignment: .top) { MeasurementChip(controller: controller).padding(.top, topBar) }
        .overlay(alignment: .bottom) { PresentationBar(model: model) }
        .overlay(alignment: .bottom) { NeatenBar(controller: controller) }
        .overlay(alignment: .bottom) { PassageBar(model: model, controller: controller) }
        .overlay(alignment: .bottom) { RoomBar(model: model, controller: controller) }
        .overlay(alignment: .bottom) { ExamplesBar(model: model, controller: controller) }
        .overlay(alignment: .top) {
            UndoNoteView(model: model, controller: controller).padding(.top, max(topBar, panels.finding ? 64 : 0))
        }
        .modifier(MediaPresentation(model: model, controller: controller))
    }

    /// The room that the bar of a geometry tool, or for setting a scale, takes at the top.
    private var topBar: Double { controller.geometry == nil && controller.scaling == nil ? 0 : GeometryBar.topRoom }

    /// Whether an optional panel is showing; dismissing it clears it.
    private func presence<T>(_ panel: ReferenceWritableKeyPath<BoardPanels, T?>) -> Binding<Bool> {
        Binding(get: { panels[keyPath: panel] != nil }, set: { if !$0 { panels[keyPath: panel] = nil } })
    }

    private func take(_ url: URL) {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        let kind = panels.importing ?? .media
        guard let data = kind == .media ? model.mediaFile(at: url) : try? Data(contentsOf: url) else { return }
        Task {
            switch kind {
            case .media: await model.insertFile(data)
            case .video: await model.insertVideo(data, named: url.lastPathComponent)
            case .attachment: await model.attachFile(data, named: url.lastPathComponent)
            case .drawing: await model.importDrawing(data, fileExtension: url.pathExtension)
            }
        }
    }

    /// Opens what a double-clicked card points at.
    private func open(_ id: UUID?) {
        guard let id, let item = editor.item(id) else { return }
        controller.activatedItem = nil
        if item.quoted != nil { model.goToSource(of: id) }
        Task {
            if case .file(let card) = item.content, !(await model.play(card, item: id)) {
                preview = await model.previewURL(for: card)
            }
            if case .board(let card) = item.content { await model.follow(card) }
            if case .link = item.content { model.showWebPage(on: id) }
        }
    }

    private var photoPicking: some ViewModifier {
        #if os(iOS)
            PhotoPicking(model: model, isPresented: $panels.pickingPhoto)
        #else
            EmptyModifier()
        #endif
    }

    private var cameraCapturing: some ViewModifier {
        #if os(iOS)
            CameraCapturing(model: model, capture: $panels.capturing)
        #else
            EmptyModifier()
        #endif
    }

    /// A field placed over the item being edited.
    @ViewBuilder private var textEditor: some View {
        if let typing = controller.typing {
            RichTextOverlay(controller: controller, session: typing, panels: panels).id(typing.item)
        } else if let id = controller.editingItem, let item = editor.item(id) {
            TextEditorOverlay(controller: controller, item: item)
                .id(id)
        }
    }
}
