import AnyColourCore
import SwiftUI
import UniformTypeIdentifiers
#if os(iOS)
    import PhotosUI
#endif

extension UTType {
    static var jsonCanvas: Self { Self(filenameExtension: "canvas", conformingTo: .json) ?? .json }
    static var markdown: Self { Self(filenameExtension: "md", conformingTo: .plainText) ?? .plainText }
    static var mermaid: Self { Self(filenameExtension: "mmd", conformingTo: .plainText) ?? .plainText }
    static var excalidraw: Self { Self(filenameExtension: "excalidraw", conformingTo: .json) ?? .json }
    /// Some of a person's own shapes, to give away.
    static var shapeSet: Self { Self(filenameExtension: ShapeShelf.fileExtension, conformingTo: .json) ?? .json }
}

/// A temporary file handed to the system save panel. It is never read into memory whole.
struct ExportedFile: FileDocument {
    static var readableContentTypes: [UTType] { [.pdf, .png, .svg, .html, .json, .jsonCanvas, .markdown, .shapeSet] }

    let url: URL
    /// What to tell the person once it is saved.
    let notes: [String]

    init(_ url: URL, notes: [String]) { (self.url, self.notes) = (url, notes) }

    /// The panel only ever writes.
    init(configuration _: ReadConfiguration) throws { throw CocoaError(.featureUnsupported) }

    func fileWrapper(configuration _: WriteConfiguration) throws -> FileWrapper { try FileWrapper(url: url) }

    /// Deletes the file, for a caller that is done with it.
    func discard() { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
}

#if os(iOS)
    struct PhotoPicking: ViewModifier {
        let model: AppModel
        @Binding var isPresented: Bool
        @State private var photo: PhotosPickerItem?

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
