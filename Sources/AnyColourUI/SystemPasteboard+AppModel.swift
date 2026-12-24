import AnyColourCanvas
import AnyColourCore
import CoreGraphics
import Foundation

/// The editing commands that go through the pasteboard.
enum EditCommand { case cut, copy, paste }

extension AppModel {
    /// Longer pasted text goes into a text box rather than onto a sticky note.
    private static let stickyLimit = 280
    private static let stickyLines = 8
    private static let gap = 24.0

    /// A menu button or its shortcut: the text being typed comes before the board.
    func run(_ command: EditCommand) {
        if GeneralPasteboard.sendToTextField(command) { return }
        switch command {
        case .cut: cut(to: GeneralPasteboard())
        case .copy: copy(to: GeneralPasteboard())
        case .paste: Task { await paste(from: GeneralPasteboard()) }
        }
    }

    func copy(to pasteboard: any SystemPasteboard) {
        guard let editor, !editor.selection.isEmpty else { return }
        editor.copy()
        pasteboard.claimForBoardItems(
            text: editor.selectedItems.map(\.text).filter { !$0.isEmpty }.joined(separator: "\n"))
    }

    func cut(to pasteboard: any SystemPasteboard) {
        copy(to: pasteboard)
        editor?.delete()
    }

    /// Pastes whichever was copied last: board items, or something from another app.
    func paste(from pasteboard: any SystemPasteboard) async {
        guard let editor else { return }
        if pasteboard.holdsBoardItems, editor.canPaste {
            editor.paste()
            return
        }
        let contents = await pasteboard.contents()
        guard self.editor === editor else { return }
        if contents.isEmpty { editor.paste() } else { await place(contents, at: nil) }
    }

    // MARK: Selection only

    func copyAsImage(to pasteboard: any SystemPasteboard) {
        if let data = selectionPNG() { pasteboard.write(png: data) }
    }

    func selectionPNG() -> Data? { exportSelection { try Exporter.png($0, images: images) } }

    func selectionPDF() -> Data? { exportSelection { try Exporter.pdf($0, images: images) } }

    private func exportSelection(_ render: (Board) throws -> Data) -> Data? {
        guard let editor, !editor.selection.isEmpty else {
            error = "Select something first."
            return nil
        }
        var board = editor.board
        (board.items, board.scenes) = (editor.selectedWithContents, [])
        do { return try render(board) } catch {
            self.error = "Nothing to export."
            return nil
        }
    }

    // MARK: Arrivals from other apps

    /// Adds what came from another app as one undo step, left to right from `point` in board
    /// coordinates, or in the middle of the view.
    func place(_ incoming: [Incoming], at point: Point?) async {
        guard let editor, let controller else { return }
        guard !incoming.isEmpty else {
            error = "There is nothing there that can go on a board."
            return
        }
        let target = point ?? visibleRect?.center ?? .zero
        await attempt {
            var made: [Item.Content] = []
            for one in incoming.prefix(Incoming.itemLimit) {
                made += try await contents(for: one, board: editor.board.id, styles: controller.styles, at: target)
            }
            guard self.editor === editor else { return }
            add(made, to: editor, from: target)
            controller.tool = .select
        }
    }

    private func add(_ made: [Item.Content], to editor: Editor, from target: Point) {
        var left: Double?
        // A PDF may still be waiting for its pages to be chosen.
        if made.isEmpty { return }
        let items = made.map { content in
            var item = Item(content: content, meta: ItemMeta(layer: editor.activeLayer))
            let size = item.frame
            let x = left ?? target.x - size.width / 2
            item.frame = Rect(x: x, y: target.y - size.height / 2, width: size.width, height: size.height)
            left = x + size.width + Self.gap
            return item
        }
        editor.change { $0.items.append(contentsOf: items) }
        editor.selection = Set(items.map(\.id))
    }

    private func contents(
        for incoming: Incoming, board: UUID, styles: InsertStyles, at point: Point
    ) async throws -> [Item.Content] {
        switch incoming {
        case .text(let text): [Self.writing(text, styles: styles)]
        case .link(let url):
            [
                .link(
                    LinkCard(
                        frame: Rect(x: 0, y: 0, width: 280, height: 64), url: url.absoluteString,
                        title: url.host() ?? url.absoluteString))
            ]
        case .image(let data): try await media(data, named: "image", board: board, at: point)
        case .pdf(let data): try await media(data, named: "document.pdf", board: board, at: point)
        case .file(let data, let name): try await media(data, named: name, board: board, at: point)
        }
    }

    private static func writing(_ text: String, styles: InsertStyles) -> Item.Content {
        let lines = text.split(separator: "\n", omittingEmptySubsequences: false)
        if text.count <= stickyLimit, lines.count <= stickyLines {
            let frame = Rect(x: 0, y: 0, width: 200, height: 200)
            var sticky = styles.sticky ?? Sticky(frame: frame)
            (sticky.frame, sticky.text) = (frame, text)
            return .sticky(sticky)
        }
        let style = styles.text ?? TextStyle()
        // About 45 characters of body text fit across the box.
        let rows = lines.reduce(0) { $0 + max(1, ($1.count + 44) / 45) }
        let frame = Rect(x: 0, y: 0, width: 420, height: Double(rows) * style.size * 1.3 + 16)
        return .text(TextBox(frame: frame, text: text, style: style))
    }

    /// Pictures and PDF pages are shown; anything else is kept inside the board as a file card.
    private func media(
        _ data: Data, named name: String, board: UUID, at point: Point
    ) async throws -> [Item.Content] {
        let store = await library.store(for: board)
        if PDFFile.isPDF(data), let file = openPDF(data, keepingFile: true) {
            return try await singlePage(of: file, data, board: board, at: point)
        }
        if let image = Exporter.decode(data), image.width > 0 {
            let asset = try await store.addAsset(data)
            images[asset] = image
            let width = min(480, Double(image.width))
            let height = width * Double(image.height) / Double(image.width)
            return [.picture(Picture(frame: Rect(x: 0, y: 0, width: width, height: height), asset: asset))]
        }
        if let video = try await videoCard(data, named: name, board: board) { return [video] }
        let asset = try await store.addAsset(data)
        return [.file(FileCard(frame: Rect(x: 0, y: 0, width: 260, height: 56), asset: asset, name: name))]
    }
}
