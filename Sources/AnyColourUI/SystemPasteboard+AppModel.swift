import AnyColourCanvas
import AnyColourCore
import CoreGraphics
import Foundation

/// The editing commands that go through the pasteboard.
enum EditCommand { case cut, copy, paste }

extension AppModel {
    private static let gap = 24.0

    /// A menu button or its shortcut: the text being typed comes before the board.
    func run(_ command: EditCommand) {
        defer { lookAtClipboard(GeneralPasteboard()) }
        if GeneralPasteboard.sendToTextField(command) { return }
        switch command {
        case .cut: cut(to: GeneralPasteboard())
        case .copy: copy(to: GeneralPasteboard())
        case .paste: Task { await paste(from: GeneralPasteboard()) }
        }
    }

    func copy(to pasteboard: any SystemPasteboard) {
        guard let editor, !editor.selection.isEmpty else {
            copyPassage(to: pasteboard)
            return
        }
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

    func copyAsImage(to pasteboard: any SystemPasteboard) async {
        guard let made = await export(.png, of: .selection) else { return }
        defer { made.discard() }
        if let data = try? Data(contentsOf: made.url) { pasteboard.write(png: data) }
    }

    /// The selected flowchart as text for Mermaid, without what covers hide.
    func copyAsMermaid(to pasteboard: any SystemPasteboard) async {
        guard let editor else { return }
        let hidden = controller?.outline.hidden ?? []
        let items = editor.selectedWithContents.filter { !hidden.contains($0.id) && !$0.isCover }
        if let frame = editor.selectedSequence, let diagram = editor.sequence(in: frame.id)?.diagram {
            let parts = editor.board.items.filter { $0.id == frame.id || $0.meta.container == frame.id }
            if parts.contains(where: { hidden.contains($0.id) || $0.isCover }) {
                error = "Part of this diagram is covered. Take the cover away to copy it as text."
            } else {
                pasteboard.write(text: diagram.text)
            }
            return
        }
        var writing: [UUID: String] = [:]
        let notes = Set(items.filter(\.isNote).map(\.id))
        for note in editor.board.unread where notes.contains(note.id) {
            writing[note.id] = await inkText.read(note) { _ in nil }
        }
        if let chart = MermaidFlowchart(describing: items, writing: writing) {
            pasteboard.write(text: chart.text)
        } else {
            error = "Select a sequence diagram, or shapes and notes that are joined by lines."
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
        if incoming.count == 1, case .text(let text) = incoming[0], let chart = MermaidFlowchart(text) {
            // Whoever would rather have the words can paste them into a note.
            await place(ImportedDrawing(chart), at: point)
            return
        }
        if incoming.count == 1, case .text(let text) = incoming[0], let drawing = ImportedDrawing(sequence: text) {
            await place(drawing, at: point)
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
        case .text(let text): [styles.writing(text)]
        case .ink(let strokes): [.ink(strokes)]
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
