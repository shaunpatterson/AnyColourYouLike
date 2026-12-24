import AnyColourCanvas
import AnyColourCore
import Foundation

public extension AppModel {
    /// Keeps any file inside the board, shown as a card. Pictures and PDFs are placed as pictures instead.
    func attachFile(_ data: Data, named name: String) async {
        guard let editor else { return }
        if PDFFile.isPDF(data), let file = openPDF(data, keepingFile: true) {
            await insert(file, data)
            return
        }
        if Exporter.decode(data) != nil {
            await insertFile(data)
            return
        }
        await attempt {
            if let video = try await videoCard(data, named: name, board: editor.board.id) {
                editor.insert(video)
                return
            }
            let asset = try await library.store(for: editor.board.id).addAsset(data)
            editor.insert(.file(FileCard(frame: centred(width: 260, height: 56), asset: asset, name: name)))
        }
        controller?.tool = .select
    }

    func insertBoardLink(_ info: BoardInfo) {
        controller?.tool = .select
        editor?.insert(.board(BoardCard(frame: centred(width: 260, height: 56), board: info.id, title: info.title)))
    }

    /// A temporary copy of an attached file, for previewing with its own name.
    func previewURL(for card: FileCard) async -> URL? {
        guard let board = editor?.board.id else { return nil }
        let name = URL(filePath: card.name).lastPathComponent
        do {
            let data = try await library.store(for: board).asset(card.asset)
            // Closing the board has already deleted the previews.
            guard editor?.board.id == board else { return nil }
            let url = try scratch.makePreviewFolder(for: card.asset)
                .appending(path: name.isEmpty || name == "/" || name == ".." ? "attachment" : name)
            try data.write(to: url, options: .atomic)
            return url
        } catch {
            self.error = "Could not open that file."
            return nil
        }
    }

    /// Opens the board a card points at.
    func follow(_ card: BoardCard) async {
        let known = await library.boards()
        guard known.contains(where: { $0.id == card.board }) else {
            error = "That board has been deleted."
            return
        }
        await open(card.board)
    }

    // MARK: Default styles

    private var stylesURL: URL { root.appending(path: "styles.json") }

    internal func savedStyles() -> InsertStyles {
        guard let data = try? Data(contentsOf: stylesURL),
            let styles = try? JSONDecoder().decode(InsertStyles.self, from: data)
        else { return InsertStyles() }
        return styles
    }

    /// Earlier versions of the app kept the words of an item along with its look.
    internal func forgetStyleWords() {
        let saved = savedStyles()
        var styles = saved
        styles.forgetWords()
        controller?.styles.forgetWords()
        if styles != saved { try? JSONEncoder().encode(styles).write(to: stylesURL, options: .atomic) }
    }

    /// Makes the selected item's look the one new items of its kind get.
    func rememberStyle() {
        guard let controller, let item = controller.editor.selectedItems.first,
            controller.styles.remember(item.content)
        else { return }
        do {
            try JSONEncoder().encode(controller.styles).write(to: stylesURL, options: .atomic)
        } catch {
            self.error = "Could not save the default style."
        }
    }

    // MARK: Presentation and timer

    func present(_ index: Int) {
        guard let scenes = editor?.board.scenes, !scenes.isEmpty else {
            error = "Add a scene first, then present it."
            return
        }
        // An audience starts with everything still to come.
        if presenting == nil { controller?.closeAllCovers() }
        let next = min(scenes.count - 1, max(0, index))
        presenting = next
        editor?.selection = []
        controller?.tool = .laser
        show(scenes[next].rect)
    }

    func endPresentation() {
        presenting = nil
        controller?.tool = .select
    }

    func startTimer(minutes: Double, from now: Date = Date()) { timerEnd = now.addingTimeInterval(minutes * 60) }

    func stopTimer() { timerEnd = nil }

    /// Selects a found item and brings it to the middle of the view.
    func reveal(_ item: Item) {
        guard let controller else { return }
        controller.tool = .select
        controller.editor.select(item.id)
        center(on: item.bounds.center)
    }

    private func center(on place: Point) {
        guard let controller else { return }
        let zoom = controller.viewport.zoom
        controller.viewport.origin = Point(
            x: place.x - viewSize.width / 2 / zoom, y: place.y - viewSize.height / 2 / zoom)
    }

    /// The part of the board an audience sees.
    private var stage: Rect? { presenting.flatMap { index in editor?.board.scenes[index].rect } }

    /// The cover "Reveal Next" would open: in the scene being presented, or else anywhere on the board.
    var nextCover: Item? { controller?.nextCover(in: stage) }

    func revealNextCover() {
        guard let controller, let next = nextCover else { return }
        controller.toggleCover(next.id)
        let middle = controller.viewport.toView(next.bounds.center)
        let isInSight = (0...viewSize.width).contains(middle.x) && (0...viewSize.height).contains(middle.y)
        if presenting == nil, !isInSight { center(on: next.bounds.center) }
    }
}

public extension AppModel {
    // MARK: Library content

    func insertSticker(_ sticker: String) {
        controller?.tool = .select
        editor?.insert(
            .text(TextBox(frame: centred(width: 96, height: 96), text: sticker, style: TextStyle(size: 64))))
    }

    func insert(_ template: BoardTemplate) {
        guard let editor else { return }
        controller?.tool = .select
        editor.insert(template, at: visibleRect.map { Point(x: $0.minX + 40, y: $0.minY + 40) } ?? .zero)
        if let area = editor.selectionFrame { show(area.insetBy(-40)) }
    }

    func insert(_ entry: ShapeLibrary.Entry) {
        controller?.tool = .select
        editor?.insert(.shape(ShapeLibrary.shape(entry, frame: centred(width: 140, height: 140))))
    }
}
