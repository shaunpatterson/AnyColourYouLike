import AnyColourCanvas
import AnyColourCore
import CoreGraphics
import Foundation

/// Picking words on the pages of a PDF: any page, however it is turned, cropped or covered.
@MainActor
enum PassagesTarget {
    static func passages(_ choices: Choices, _ folder: URL) async throws {
        let text = choices.below(4) == 0 ? try file(choices) : made(choices)
        let editor = Editor(board: choices.board(atMost: 4))
        let page = Item(
            id: choices.uuid(), content: .picture(picture(choices)), rotation: choices.pick([0, 0, 0.5, -2]))
        editor.change { $0.items.append(page) }
        choices.several(upTo: 3) { _ in
            var cover = Shape(kind: .rectangle, frame: choices.rect())
            (cover.frame.width, cover.frame.height) = (choices.number(10...300), choices.number(10...300))
            let corner = page.frame.center - Point(x: choices.number(-200...200), y: choices.number(-200...200))
            (cover.frame.x, cover.frame.y) = (corner.x, corner.y)
            editor.selection = [editor.insert(.shape(cover))]
            editor.setCover(true)
        }
        let start = editor.board
        let controller = CanvasController(editor: editor)
        if choices.once(in: 3) {
            controller.viewport = Viewport(origin: page.frame.center, zoom: choices.pick([1, 0.05, 8]))
        }
        controller.beginPickingWords(on: page.id, text)
        var time = 0.0
        try choices.several(upTo: 16) { _ in
            let name = step(controller, page.id, text, choices, &time)
            try Checks.canBeRead(editor.board, "after “\(name)” with words picked")
            try hidesCovered(controller, page.id, text)
        }
        controller.pointerUp(at: .zero, time: time)
        controller.editingItem = nil
        editor.endTransaction()
        try Checks.isSettled(editor, "after picking words")
        try await Checks.survivesSaving(editor.board, choices, in: folder)
        try links(editor.board, choices)
        while editor.canUndo { editor.undo() }
        try require(editor.board.items.count <= start.items.count, "undo left something of a passage")
    }

    private static func step(
        _ controller: CanvasController, _ page: UUID, _ text: PageText, _ choices: Choices, _ time: inout Double
    ) -> String {
        time += 1
        let now = time
        let steps: [(String, () -> Void)] = [
            ("next word", { controller.stepPassage(forward: choices.once(in: 2), extending: choices.once(in: 2)) }),
            (
                "arrow",
                {
                    let way = choices.pick(CanvasKey.Direction.self)
                    controller.press(.arrow(way, shift: choices.once(in: 2), option: false), in: nil)
                }
            ),
            ("drag over words", { drag(over: page, controller, choices, now) }),
            ("highlight", { controller.highlightPassage() }), ("note", { controller.makeNoteFromPassage() }),
            ("begin", { controller.beginPickingWords(on: page, text) }),
            ("covers", { controller.editor.board.covers.first.map { controller.toggleCover($0.id) } }),
            (
                "source",
                {
                    for item in controller.editor.board.items where item.quoted != nil {
                        controller.goToSource(of: item.id, viewWidth: 800, viewHeight: 600)
                    }
                }
            ),
        ]
        guard choices.below(8) > 0 else { return PointerSteps.take(on: controller, choices, &time) }
        let (name, run) = choices.pick(steps)
        choices.note(name)
        run()
        return name
    }

    private static func drag(over page: UUID, _ controller: CanvasController, _ choices: Choices, _ time: Double) {
        guard let box = controller.editor.item(page)?.bounds else { return }
        func place() -> Point {
            controller.viewport.toView(
                Point(x: box.x + choices.number(0...1) * box.width, y: box.y + choices.number(0...1) * box.height))
        }
        controller.pointerDown(at: place(), time: time, extending: choices.once(in: 3))
        choices.several(upTo: 4) { i in controller.pointerMoved(to: place(), time: time + Double(i + 1) / 60) }
        controller.pointerUp(at: place(), time: time + 0.5)
    }

    // MARK: Covered words

    /// No word under a closed cover is ever given out. A page may have the same word twice, one covered and one in
    /// sight, so it is not enough to look for its letters.
    private static func hidesCovered(_ controller: CanvasController, _ id: UUID, _ text: PageText) throws {
        guard let passage = controller.passage, let place = controller.passagePlace,
            let i = controller.editor.board.items.firstIndex(where: { $0.id == id })
        else { return }
        let items = controller.editor.board.items
        try require(!passage.text.isEmpty, "a passage without words")
        let marks = controller.passageMarks.joined()
        try require(marks.allSatisfy { $0.x.isFinite && $0.y.isFinite }, "a passage is nowhere")
        let covers = items[(i + 1)...].filter { $0.isCover && !controller.isOpen($0) }.map(\.bounds)
        let seen = text.words[place.range.clamped(to: 0...max(0, text.words.count - 1))].filter { word in
            guard let box = bounds(of: word.box, on: items[i]) else { return true }
            return !covers.contains { cover in
                min(cover.maxX, box.maxX) - max(cover.minX, box.minX) > 0.01
                    && min(cover.maxY, box.maxY) - max(cover.minY, box.minY) > 0.01
            }
        }
        try require(isMade(passage.text, of: seen.map(\.text)), "a covered word was given out: \(passage.text)")
        try require(place.lines.allSatisfy { isMade($0, of: seen.map(\.box)) }, "a covered word was marked")
    }

    /// Whether a text is some of these words, in their order, with nothing between them but spaces and ellipses.
    static func isMade(_ text: String, of words: [String]) -> Bool {
        func letters(_ text: String) -> [Character] { text.filter { !$0.isWhitespace && $0 != "…" } }
        let whole = letters(text)
        // How much of the text the words so far can account for. Each may also have been left out.
        var reached: Set = [0]
        for word in words.map(letters) where !word.isEmpty {
            for start in reached where whole[start...].starts(with: word) { reached.insert(start + word.count) }
        }
        return reached.contains(whole.count)
    }

    /// Whether a line is as long as the words in it, so that no other word has made it longer.
    static func isMade(_ line: Rect, of words: [Rect]) -> Bool {
        // Joining boxes costs the last digit, and pages are one across.
        let slack = 1e-9
        let inside = words.filter(line.insetBy(-slack).encloses)
        guard let first = inside.first else { return false }
        return inside.dropFirst().reduce(first) { $0.union($1) }.insetBy(-slack).encloses(line)
    }

    /// The box on the board around a word, or `nil` when the page is no picture any more.
    private static func bounds(of word: Rect, on page: Item) -> Rect? {
        guard case .picture(let picture) = page.content else { return nil }
        let (frame, crop) = (picture.frame, picture.crop)
        let corners = [(word.minX, word.minY), (word.maxX, word.minY), (word.maxX, word.maxY), (word.minX, word.maxY)]
            .map { x, y in
                var (across, down) = ((x - crop.x) / crop.width, (y - crop.y) / crop.height)
                if picture.flipHorizontal == true { across = 1 - across }
                if picture.flipVertical == true { down = 1 - down }
                return Point(x: frame.x + across * frame.width, y: frame.y + down * frame.height)
                    .rotated(by: page.rotation, around: frame.center)
            }
        return corners.dropFirst().reduce(Rect(corners[0], corners[0])) { $0.union(Rect($1, $1)) }
    }

    // MARK: Links

    /// The lines that notes and highlights keep, also when a file has them wrong.
    private static func links(_ board: Board, _ choices: Choices) throws {
        for link in board.items.compactMap(\.meta.source).prefix(3) {
            let bytes = try choices.damagedFile(JSONEncoder().encode(link))
            guard let read = KeptFile.read(PassageLink.self, from: bytes) else { continue }
            let page = Rect(x: 0, y: 0, width: 1, height: 1).insetBy(-1e-9)
            let isOnPage = read.lines.allSatisfy { page.encloses($0) && $0.width > 0 && $0.height > 0 }
            try require(isOnPage && !read.lines.isEmpty, "a passage is beside its page: \(read.lines)")
            let again = KeptFile.read(PassageLink.self, from: try JSONEncoder().encode(read))
            try require(again?.page == read.page && again?.lines.count == read.lines.count, "a passage is not kept")
        }
    }

    // MARK: Samples

    private static func picture(_ choices: Choices) -> Picture {
        var picture = Picture(frame: choices.rect(), asset: PackageFiles.name(of: Pictures.pdf), page: 1)
        // Where the pointer gets to.
        (picture.frame.x, picture.frame.y) = (choices.number(0...300), choices.number(0...300))
        (picture.frame.width, picture.frame.height) = (choices.number(50...600), choices.number(50...600))
        if choices.once(in: 3) { picture.crop = Rect(x: 0.1, y: 0.2, width: 0.5, height: 0.6) }
        picture.flipHorizontal = choices.once(in: 4) ? true : nil
        picture.flipVertical = choices.once(in: 4) ? true : nil
        return picture
    }

    /// Words in lines, each a word that is on the page only once.
    private static func made(_ choices: Choices) -> PageText {
        var words: [PageText.Word] = []
        for line in 0..<(1 + choices.below(6)) {
            choices.several(upTo: 8) { i in
                var box = Rect(x: 0.05 + 0.12 * Double(i), y: 0.05 + 0.15 * Double(line), width: 0.1, height: 0.05)
                // Files say all sorts of things.
                if choices.once(in: 20) { box = Rect(x: choices.number(-1...1), y: 0.9, width: 1.5, height: 1e-6) }
                words.append(.init("w\(words.count)", box: box, isJoined: choices.once(in: 10)))
            }
        }
        return PageText(words)
    }

    // MARK: Files

    /// The words of a PDF whose every word has a known place.
    private static func file(_ choices: Choices) throws -> PageText {
        let turn = choices.pick([0, 90, 180, 270])
        let (left, bottom) = (choices.pick([0, 50, -100]), choices.pick([0, 30]))
        let lines = (0..<(1 + choices.below(6))).map { "\($0)a \($0)b \($0)c" }
        let content = lines.enumerated().map { i, line in
            "BT /F1 12 Tf \(left + 20) \(bottom + 250 - 30 * i) Td (\(line)) Tj ET"
        }
        .joined(separator: "\n")
        let source = Data(
            """
            %PDF-1.4
            1 0 obj <</Type /Catalog /Pages 2 0 R>> endobj
            2 0 obj <</Type /Pages /Kids [3 0 R] /Count 1>> endobj
            3 0 obj <</Type /Page /Parent 2 0 R /MediaBox [-200 -200 600 600] /Rotate \(turn) /Contents 4 0 R \
            /CropBox [\(left) \(bottom) \(left + 200) \(bottom + 300)] /Resources <</Font <</F1 5 0 R>>>> >> endobj
            4 0 obj <</Length \(content.utf8.count)>> stream
            \(content)
            endstream endobj
            5 0 obj <</Type /Font /Subtype /Type1 /BaseFont /Helvetica>> endobj
            trailer <</Root 1 0 R /Size 6>>
            %%EOF
            """.utf8)
        let isWhole = choices.below(2) == 0
        let bytes =
            isWhole ? source : choices.once(in: 2) ? choices.damagedNumbers(source) : choices.damagedBytes(source)
        choices.note(bytes.text)
        guard let file = try? PDFFile(bytes) else {
            try require(!isWhole, "a PDF was refused")
            return PageText([])
        }
        let text = file.words(ofPage: 1)
        for word in text.words {
            let sum = abs(word.box.x) + abs(word.box.y) + word.box.width + word.box.height
            try require(sum.isFinite && word.box.width > 0, "a word is nowhere: \(word)")
            try require(!word.text.isEmpty, "a word without letters")
        }
        guard isWhole else { return text }
        try require(text.words.count == 3 * lines.count, "\(text.words.count) words on \(lines.count) lines")
        for (i, word) in text.words.enumerated() {
            // From the top left of the page as it is stored, and then as it is read.
            let (across, down) = (word.box.midX, word.box.midY)
            let upright =
                switch turn {
                case 90: Point(x: down, y: 1 - across)
                case 180: Point(x: 1 - across, y: 1 - down)
                case 270: Point(x: 1 - down, y: across)
                default: Point(x: across, y: down)
                }
            let line = (50.0 + 30 * Double(i / 3)) / 300
            try require(abs(upright.y - line) < 0.03 && upright.x < 0.5, "“\(word.text)” is at \(upright), not \(line)")
        }
        return text
    }
}
