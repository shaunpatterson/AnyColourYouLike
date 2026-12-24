import AnyColourCanvas
import AnyColourCore
import CoreGraphics
import Foundation
import Observation

/// What handwriting and pictures say, read as it is needed and remembered while the app runs.
@MainActor
@Observable
final class InkText {
    /// What each drawing and picture of the open board says.
    var drawings: [UUID: String] = [:]
    /// The words in the drawings and pictures of each searched board, as they were when last modified.
    @ObservationIgnored var boards: [UUID: (modified: Date, text: String)] = [:]
    /// Reads the boards that are new to the library search, or have changed.
    @ObservationIgnored var indexing: Task<Void, Never>?
    /// Readings by a fingerprint of the ink, so that unchanged ink is not read again.
    @ObservationIgnored private var readings: [Int: String] = [:]
    /// Replaced in tests to count the readings.
    @ObservationIgnored var recognize: @MainActor ([Stroke]) async throws -> String = {
        try await Handwriting.recognize($0)
    }

    /// Readings of pictures. An asset never changes, so neither does what a given part of it says.
    @ObservationIgnored private var pictures: [PicturePart: String] = [:]
    /// Replaced in tests to count the readings.
    @ObservationIgnored var recognizePicture: @MainActor (CGImage) async throws -> String = {
        try await Handwriting.recognize(image: $0)
    }

    /// The part of a picture, or of a page of a PDF, that is not cropped away.
    private struct PicturePart: Hashable {
        let asset: String
        let part: PDFFile.Part

        init(_ picture: Picture) {
            (asset, part) = (picture.asset, PDFFile.Part(page: picture.page ?? 1, crop: picture.crop))
        }
    }

    func known(_ picture: Picture) -> String? { pictures[PicturePart(picture)] }

    /// Takes in what a picture says from somewhere better than reading its pixels.
    func learn(_ text: String, from picture: Picture) { pictures[PicturePart(picture)] = text }

    /// What an item says, on one line.
    func known(_ item: Item) -> String? {
        switch item.content {
        case .ink(let strokes): known(strokes)
        case .picture(let picture): known(picture)?.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        default: nil
        }
    }

    /// The words in a drawing or picture, on one line. `fetch` is asked for the picture only when it has not been read.
    func read(_ item: Item, image fetch: (Picture) async -> CGImage?) async -> String? {
        if let text = known(item) { return text }
        switch item.content {
        case .ink(let strokes): return await read(strokes)
        case .picture(let picture):
            let started = generation
            guard let image = await fetch(picture), started == generation else { return nil }
            _ = await read(picture, from: image)
            return known(item)
        default: return nil
        }
    }

    /// The words that can be seen in a picture, or `nil` if it could not be read this time.
    func read(_ picture: Picture, from image: CGImage) async -> String? {
        if let text = known(picture) { return text }
        let (width, height) = (Double(image.width), Double(image.height))
        let crop = CGRect(
            x: picture.crop.x * width, y: picture.crop.y * height, width: picture.crop.width * width,
            height: picture.crop.height * height)
        let started = generation
        guard let part = image.cropping(to: crop), let text = try? await recognizePicture(part) else { return nil }
        if started == generation { pictures[PicturePart(picture)] = text }
        return text
    }

    /// Handwriting is read again, because the reader has learnt something.
    func forget() {
        readings = [:]
        boards = [:]
    }

    /// Goes up when readings are forgotten, so that one still under way then is not remembered after all.
    @ObservationIgnored private(set) var generation = 0

    /// Remembers nothing of what a locked board says. Readings do not tell which board they are from, so all go.
    func forgetReadings(of board: UUID) {
        generation += 1
        (drawings, readings, pictures) = ([:], [:], [:])
        boards[board] = nil
    }

    func known(_ strokes: [Stroke]) -> String? { readings[Self.fingerprint(strokes)] }

    /// The words in the ink, on one line, or `nil` if it could not be read this time.
    func read(_ strokes: [Stroke]) async -> String? {
        let key = Self.fingerprint(strokes)
        if let text = readings[key] { return text }
        let started = generation
        guard let text = try? await recognize(strokes) else { return nil }
        let line = text.replacingOccurrences(of: "\n", with: " ")
        if started == generation { readings[key] = line }
        return line
    }

    /// Covers what changes the writing. Colour, and moving the drawing as a whole, do not.
    private static func fingerprint(_ strokes: [Stroke]) -> Int {
        var hasher = Hasher()
        let origin = strokes.first?.transform ?? .identity
        for stroke in strokes {
            let t = stroke.transform
            for value in [t.a, t.b, t.c, t.d] { hasher.combine(value) }
            hasher.combine(((t.tx - origin.tx) * 16).rounded())
            hasher.combine(((t.ty - origin.ty) * 16).rounded())
            hasher.combine(stroke.points.count)
            for p in stroke.points {
                hasher.combine(p.x)
                hasher.combine(p.y)
                hasher.combine(p.width)
            }
            for element in stroke.mask?.elements ?? [] { hasher.combine(element.coordinates) }
        }
        return hasher.finalize()
    }
}

private extension Item {
    /// Whether it shows words that nobody typed.
    var mayHoldUnreadWords: Bool {
        switch content {
        case .ink, .picture: true
        default: false
        }
    }
}

extension AppModel {
    /// Visible items matching `query` by their text, comment, handwriting or the words in a picture or PDF page,
    /// front to back.
    func find(_ query: String) -> [Item] {
        guard let editor, !query.isEmpty else { return [] }
        let typed = Set(editor.find(query).map(\.id))
        return editor.board.visibleItems.reversed().filter { item in
            typed.contains(item.id) || inkText.drawings[item.id]?.localizedCaseInsensitiveContains(query) == true
        }
    }

    /// Reads the drawings and pictures on the open board for `find`. Cancel it when the board changes.
    func readHandwriting() async {
        guard let editor else { return }
        let items = editor.board.visibleItems.filter(\.mayHoldUnreadWords)
        inkText.drawings = Dictionary(items.compactMap { item in inkText.known(item).map { (item.id, $0) } }) { $1 }
        await readPageText(of: items, on: editor.board.id)
        for item in items where inkText.drawings[item.id] == nil {
            if Task.isCancelled { return }
            let text = await inkText.read(item) { await image(of: $0, on: editor.board.id) }
            if Task.isCancelled || self.editor !== editor { return }
            inkText.drawings[item.id] = text
        }
    }

    /// Puts the words that can be seen in the selected picture or PDF page in a text box below it.
    func addTextFromPicture() async {
        guard let editor, let item = editor.selectedItems.first, case .picture(let picture) = item.content
        else { return }
        let board = editor.board.id
        await readPageText(of: [item], on: board)
        _ = await inkText.read(item) { await image(of: $0, on: board) }
        // The board may have closed, or the picture gone, while it was read.
        guard self.editor === editor, let area = editor.item(item.id)?.bounds else { return }
        guard let text = inkText.known(picture), !text.isEmpty else {
            error = "No text was found in that picture."
            return
        }
        controller?.tool = .select
        editor.insert(.text(Self.textBox(text, below: area)))
    }

    /// A box big enough for `text`.
    private static func textBox(_ text: String, below area: Rect) -> TextBox {
        let style = TextStyle()
        let letter = style.size * 0.56
        let padding = 24.0
        let lines = text.split(separator: "\n", omittingEmptySubsequences: false)
        let longest = Double(lines.map(\.count).max() ?? 0)
        let width = min(480, max(160, longest * letter + padding))
        let rows = lines.reduce(0.0) { $0 + max(1, (Double($1.count) * letter / (width - padding)).rounded(.up)) }
        let frame = Rect(x: area.minX, y: area.maxY + style.size, width: width, height: rows * style.size * 1.4 + 16)
        return TextBox(frame: frame, text: text, style: style)
    }

    /// Boards whose title, tags, text, handwriting, pictures or PDF pages contain `query`. They are
    /// read into an index in the background, so that typing does not read every board again.
    func searchBoards(_ query: String) async -> [BoardInfo] {
        let typed = Set(await library.search(query).map(\.id))
        let live = await library.boards()
        indexHandwriting(live)
        return live.filter { info in
            typed.contains(info.id)
                || info.locked != true
                    && inkText.boards[info.id]?.text.localizedCaseInsensitiveContains(query) == true
        }
    }

    private func indexHandwriting(_ live: [BoardInfo]) {
        guard inkText.indexing == nil else { return }
        let stale = live.filter { $0.locked != true && inkText.boards[$0.id]?.modified != $0.modified }
        guard !stale.isEmpty else { return }
        inkText.indexing = Task {
            for info in stale { await index(info) }
            inkText.indexing = nil
            if !query.isEmpty { await refresh() }
        }
    }

    private func index(_ info: BoardInfo) async {
        // A board that cannot be loaded has nothing to find until it changes.
        let started = inkText.generation
        let store = await library.store(for: info.id)
        let items = (try? await store.load())?.items ?? []
        await readPageText(of: items, on: info.id)
        var lines: [String] = []
        for item in items {
            let text = await inkText.read(item) { await image(of: $0, on: info.id) }
            if let text { lines.append(text) }
            // It may be this board that has just been locked. If not, the next search reads it again.
            guard started == inkText.generation else { return }
        }
        inkText.boards[info.id] = (info.modified, lines.joined(separator: "\n"))
    }
}
