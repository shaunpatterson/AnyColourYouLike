/// Which camera is open over the board.
enum CameraCapture: String, Identifiable {
    case scan, photo
    var id: String { rawValue }
}

#if os(iOS)
    import SwiftUI
    import UIKit
    import VisionKit

    /// The Insert menu entries that use the camera, shown only where they can work.
    struct CameraButtons: MenuContent {
        let panels: BoardPanels

        var entries: [MenuEntry] {
            if VNDocumentCameraViewController.isSupported {
                MenuCommand("Scan Documents", systemImage: "doc.viewfinder") { panels.capturing = .scan }
            }
            if UIImagePickerController.isSourceTypeAvailable(.camera) {
                MenuCommand("Take Photo", systemImage: "camera") { panels.capturing = .photo }
            }
        }
    }

    /// Shows the scanner or camera full screen and puts what it captures on the board.
    struct CameraCapturing: ViewModifier {
        let model: AppModel
        @Binding var capture: CameraCapture?

        func body(content: Content) -> some View {
            content.fullScreenCover(item: $capture) { kind in
                Group {
                    switch kind {
                    case .scan: DocumentScanner(finish: finish)
                    case .photo: Camera(finish: finish)
                    }
                }
                .ignoresSafeArea()
            }
        }

        private func finish(_ pages: [Data]) {
            capture = nil
            Task { await model.insertPictures(pages) }
        }
    }

    /// VisionKit's scanner: finds the edges of each page and straightens it.
    private struct DocumentScanner: UIViewControllerRepresentable {
        let finish: ([Data]) -> Void

        func makeCoordinator() -> Coordinator { Coordinator(finish: finish) }

        func makeUIViewController(context: Context) -> VNDocumentCameraViewController {
            let scanner = VNDocumentCameraViewController()
            scanner.delegate = context.coordinator
            return scanner
        }

        func updateUIViewController(_: VNDocumentCameraViewController, context _: Context) {}

        final class Coordinator: NSObject, VNDocumentCameraViewControllerDelegate {
            let finish: ([Data]) -> Void

            init(finish: @escaping ([Data]) -> Void) { self.finish = finish }

            func documentCameraViewController(
                _: VNDocumentCameraViewController, didFinishWith scan: VNDocumentCameraScan
            ) {
                finish((0..<scan.pageCount).compactMap { scan.imageOfPage(at: $0).uprightJPEG })
            }

            func documentCameraViewControllerDidCancel(_: VNDocumentCameraViewController) { finish([]) }

            func documentCameraViewController(_: VNDocumentCameraViewController, didFailWithError _: any Error) {
                finish([])
            }
        }
    }

    private struct Camera: UIViewControllerRepresentable {
        let finish: ([Data]) -> Void

        func makeCoordinator() -> Coordinator { Coordinator(finish: finish) }

        func makeUIViewController(context: Context) -> UIImagePickerController {
            let picker = UIImagePickerController()
            picker.sourceType = .camera
            picker.delegate = context.coordinator
            return picker
        }

        func updateUIViewController(_: UIImagePickerController, context _: Context) {}

        final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
            let finish: ([Data]) -> Void

            init(finish: @escaping ([Data]) -> Void) { self.finish = finish }

            func imagePickerController(
                _: UIImagePickerController,
                didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]
            ) {
                finish([(info[.originalImage] as? UIImage)?.uprightJPEG].compactMap(\.self))
            }

            func imagePickerControllerDidCancel(_: UIImagePickerController) { finish([]) }
        }
    }

    private extension UIImage {
        /// JPEG with the pixels themselves turned upright: the board ignores orientation tags.
        var uprightJPEG: Data? {
            let format = UIGraphicsImageRendererFormat()
            format.scale = scale
            format.opaque = true
            return UIGraphicsImageRenderer(size: size, format: format)
                .jpegData(withCompressionQuality: 0.9) { _ in draw(at: .zero) }
        }
    }
#endif
