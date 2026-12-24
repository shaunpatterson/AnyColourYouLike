import AnyColourCore
import SwiftUI
import UniformTypeIdentifiers

/// The person's own shapes, at the top of the shape library.
struct MyShapesSection: View {
    let model: AppModel
    let query: String
    let done: () -> Void

    @State private var message: String?
    @State private var renaming: MyShape?
    @State private var name = ""
    @State private var deleting: MyShape?
    @State private var exporting: ExportedFile?
    @State private var isImporting = false

    private static let tileWidth = 112.0

    var body: some View {
        let shapes = MyShape.search(query, in: model.myShapes)
        VStack(alignment: .leading, spacing: 12) {
            if query.isEmpty || !shapes.isEmpty { header }
            // It takes the place of an alert, which cannot open over a sheet.
            if let message { Text(message).font(.callout).accessibilityIdentifier("shapeMessage") }
            if model.myShapes.isEmpty, query.isEmpty {
                Text("Select something on a board, then choose Save to My Shapes in the Shapes menu.")
                    .font(.callout).foregroundStyle(.secondary)
            }
            LazyVGrid(columns: [GridItem(.adaptive(minimum: Self.tileWidth), alignment: .top)], spacing: 12) {
                ForEach(shapes) { shape in
                    MyShapeTile(model: model, shape: shape) {
                        run {
                            try await model.insert(shape)
                            done()
                        }
                    } actions: {
                        actions(for: shape)
                    }
                }
            }
        }
        .modifier(ShapeFiles(exporting: $exporting, isImporting: $isImporting, take: take))
        .alert("Rename Shape", isPresented: isShown($renaming), presenting: renaming) { shape in
            TextField("Name", text: $name)
            Button("Rename") { [name] in run { try await model.renameShape(shape, to: name) } }
            Button("Cancel", role: .cancel) {}
        }
        .alert(
            "Delete “\(deleting?.name ?? "")”?", isPresented: isShown($deleting), presenting: deleting
        ) { shape in
            Button("Delete", role: .destructive) { run { try await model.deleteShape(shape) } }
            Button("Cancel", role: .cancel) {}
        } message: { _ in
            Text("It is deleted from your other devices too. Boards it is on stay as they are.")
        }
    }

    private var header: some View {
        HStack {
            Text("My Shapes").font(.headline).accessibilityAddTraits(.isHeader)
            Spacer()
            Menu {
                Button("Import Shapes…", systemImage: "square.and.arrow.down") { isImporting = true }
                Button("Export All My Shapes…", systemImage: "square.and.arrow.up") { export(model.myShapes) }
                    .disabled(model.myShapes.isEmpty)
            } label: {
                Label("Import and Export", systemImage: "square.and.arrow.up.on.square")
                    .labelStyle(.iconOnly).hitTarget()
            }
            .menuIndicator(.hidden)
            .fixedSize()
            .help("Import and Export")
            .accessibilityIdentifier("shapeFiles")
        }
    }

    @ViewBuilder private func actions(for shape: MyShape) -> some View {
        Button("Rename…", systemImage: "pencil") { (name, renaming) = (shape.name, shape) }
        Button("Export…", systemImage: "square.and.arrow.up") { export([shape]) }
        Button("Delete…", systemImage: "trash", role: .destructive) { deleting = shape }
    }

    private func export(_ shapes: [MyShape]) { run { exporting = try await model.exportShapes(shapes) } }

    private func take(_ url: URL) {
        run {
            guard case .file(let data, _) = Incoming.file(at: url) else { throw MyShapeError.nothingToRead }
            message = try await model.importShapes(data)
        }
    }

    private func run(_ action: @escaping () async throws -> Void) {
        message = nil
        Task { do { try await action() } catch { message = AppModel.words(for: error) } }
    }

    private func isShown(_ shape: Binding<MyShape?>) -> Binding<Bool> {
        Binding(get: { shape.wrappedValue != nil }, set: { if !$0 { shape.wrappedValue = nil } })
    }
}

/// The system's panels for files of shapes.
private struct ShapeFiles: ViewModifier {
    @Binding var exporting: ExportedFile?
    @Binding var isImporting: Bool
    let take: (URL) -> Void

    func body(content: Content) -> some View {
        content
            .fileImporter(isPresented: $isImporting, allowedContentTypes: [.shapeSet]) { result in
                if case .success(let url) = result { take(url) }
            }
            .fileExporter(
                isPresented: Binding(get: { exporting != nil }, set: { if !$0 { exporting = nil } }),
                document: exporting, contentType: .shapeSet,
                defaultFilename: exporting?.url.deletingPathExtension().lastPathComponent
            ) { _ in
                exporting?.discard()
                exporting = nil
            }
    }
}

/// One shape: touch the picture to add it to the board, or the name for what else can be done with it.
private struct MyShapeTile<Actions: View>: View {
    let model: AppModel
    let shape: MyShape
    let insert: () -> Void
    @ViewBuilder let actions: Actions
    @State private var picture: CGImage?
    @State private var isUnreadable = false

    private static var height: Double { 72 }
    private static var corner: Double { 8 }

    init(
        model: AppModel, shape: MyShape, insert: @escaping () -> Void, @ViewBuilder actions: () -> Actions
    ) {
        (self.model, self.shape, self.insert, self.actions) = (model, shape, insert, actions())
    }

    var body: some View {
        VStack(spacing: 0) {
            Button(action: insert) {
                ZStack {
                    // Shapes are made for paper, and drawn on it in Dark Mode too.
                    RoundedRectangle(cornerRadius: Self.corner).fill(.white)
                    if let picture { Image(decorative: picture, scale: 1).resizable().scaledToFit().padding(4) }
                    if isUnreadable { Image(systemName: "exclamationmark.triangle").foregroundStyle(.gray) }
                }
                .overlay { RoundedRectangle(cornerRadius: Self.corner).stroke(.quaternary) }
                .frame(height: Self.height)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .help(shape.name)
            .accessibilityLabel(shape.name)
            .accessibilityHint(isUnreadable ? "Damaged" : "Adds it to the board")
            .accessibilityIdentifier("myShape")
            Menu {
                actions
            } label: {
                HStack(spacing: 4) {
                    Text(shape.name).lineLimit(1)
                    Image(systemName: "chevron.down").imageScale(.small)
                }
                .font(.caption)
                .frame(maxWidth: .infinity, minHeight: HitTarget.side)
                .contentShape(.rect)
            }
            .menuIndicator(.hidden)
            .buttonStyle(.plain)
            .accessibilityLabel("Options for \(shape.name)")
            .accessibilityIdentifier("myShapeOptions")
        }
        .contextMenu { actions }
        .task(id: shape.file) {
            picture = await model.picture(of: shape)
            isUnreadable = picture == nil && !Task.isCancelled
        }
    }
}
