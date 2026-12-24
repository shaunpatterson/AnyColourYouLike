import SwiftUI
import UniformTypeIdentifiers
#if os(iOS)
    import PhotosUI
#endif

extension UTType {
    static var jsonCanvas: Self { Self(filenameExtension: "canvas", conformingTo: .json) ?? .json }
    static var markdown: Self { Self(filenameExtension: "md", conformingTo: .plainText) ?? .plainText }
    static var excalidraw: Self { Self(filenameExtension: "excalidraw", conformingTo: .json) ?? .json }
}

/// Bytes handed to the system save panel.
struct ExportedFile: FileDocument {
    static var readableContentTypes: [UTType] { [.pdf, .png, .svg, .json, .jsonCanvas, .markdown] }
    var data: Data

    init(data: Data) { self.data = data }

    init(configuration: ReadConfiguration) {
        data = configuration.file.regularFileContents ?? Data()
    }

    func fileWrapper(configuration _: WriteConfiguration) -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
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
