import AnyColourCanvas
import AnyColourCore
import CoreGraphics
import Foundation

public extension AppModel {
    // MARK: Insert and export

    /// The board rectangle now visible.
    var visibleRect: Rect? {
        guard let viewport = controller?.viewport else { return nil }
        return Rect(
            viewport.origin, viewport.toBoard(Point(x: viewSize.width, y: viewSize.height)))
    }

    internal func centred(width: Double, height: Double) -> Rect {
        let center = visibleRect?.center ?? .zero
        return Rect(x: center.x - width / 2, y: center.y - height / 2, width: width, height: height)
    }

    /// Places an image, or each page of a PDF, in the middle of the view.
    func insertFile(_ data: Data) async {
        guard let editor else { return }
        let pages = PDFPages.render(data) ?? [data]
        var offset = 0.0
        await attempt {
            for page in pages {
                guard let image = Exporter.decode(page) else {
                    error = "That file is not an image or PDF."
                    return
                }
                let asset = try await library.store(for: editor.board.id).addAsset(page)
                images[asset] = image
                let width = min(480, Double(image.width))
                let height = width * Double(image.height) / Double(image.width)
                var frame = centred(width: width, height: height)
                frame.x += offset
                offset += width + 24
                editor.insert(.picture(Picture(frame: frame, asset: asset)))
            }
        }
        controller?.tool = .select
    }

    func insertTable() {
        controller?.tool = .select
        editor?.insert(.table(Table(frame: centred(width: 360, height: 160), rows: 4, columns: 3)))
    }

    func insertLink(_ address: String) {
        guard let url = URL(string: address.contains("://") ? address : "https://\(address)"),
            let host = url.host()
        else {
            error = "That is not a web address."
            return
        }
        controller?.tool = .select
        editor?.insert(.link(LinkCard(frame: centred(width: 280, height: 64), url: url.absoluteString, title: host)))
    }

    func show(_ rect: Rect) {
        controller?.viewport.show(rect, viewWidth: viewSize.width, viewHeight: viewSize.height)
    }

    func zoomToFit() {
        if let board = editor?.board, let area = Exporter.contentRect(board) { show(area) }
    }

    func zoom(by factor: Double) {
        controller?.viewport.zoom(by: factor, at: Point(x: viewSize.width / 2, y: viewSize.height / 2))
    }

    func exportPDF() -> Data? { export { try Exporter.pdf($0, images: images) } }

    func exportPNG() -> Data? { export { try Exporter.png($0, images: images) } }

    private func export(_ render: (Board) throws -> Data) -> Data? {
        guard let board = editor?.board else { return nil }
        do { return try render(board) } catch {
            self.error = "Nothing to export."
            return nil
        }
    }
}
