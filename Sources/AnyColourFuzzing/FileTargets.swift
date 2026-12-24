import AnyColourCanvas
import AnyColourCore
import Foundation

/// Files this app reads back, which others may have made or damaged.
@MainActor
enum FileTargets {
    // MARK: Boards

    static func board(_ choices: Choices, _ folder: URL) async throws {
        guard let board = try await opened(choices, folder, assets: [:]) else { return }
        try Checks.canBeKept(board, "as opened")
        try await Checks.survivesSaving(board, choices, in: folder)
        let outline = BoardOutline(board)
        try require(Set(outline.rows.map(\.id)).count == outline.rows.count, "something is in the outline twice")
        let editor = Editor(board: board)
        try Checks.isIndexed(editor, "as opened")
        // Damaged numbers may be past settling, but whatever is done to them has to stay fit to be saved.
        let controller = CanvasController(editor: editor)
        controller.checkBoxFinder = BoardRenderer.checkBox(in:at:reach:)
        let usesPointer = choices.once(in: 3)
        var time = 0.0
        try choices.several(upTo: 6) { _ in
            let name =
                usesPointer
                ? PointerSteps.take(on: controller, choices, &time) : EditingSteps.take(on: editor, choices)
            try Checks.canBeKept(editor.board, "after “\(name)” on a damaged board")
        }
        controller.pointerUp(at: .zero, time: time)
        controller.editingItem = nil
        controller.finishNeatening()
        editor.endTransaction()
        while editor.canRedo { editor.redo() }
        while editor.canUndo { editor.undo() }
        try require(editor.board == board, "undo did not bring back a damaged board")
    }

    /// A board from a damaged package, or `nil` if it was turned away.
    static func opened(_ choices: Choices, _ folder: URL, assets: [String: Data]) async throws -> Board? {
        let sample = choices.board(atMost: 14, assets: assets.keys.sorted())
        let package = folder.appending(path: "Sample.anycolour")
        let whole = try PackageFiles(sample, assets: assets)
        if choices.once(in: 10) {
            try whole.put(in: package)
            let loaded = try await BoardStore(url: package).load()
            try require(
                try Checks.same(loaded, sample), "opening changed the board: \(Checks.difference(sample, loaded))")
            return loaded
        }
        let files = try choices.damagedPackage(sample, assets: assets)
        choices.note(files.manifest.text)
        for chunk in files.chunks.values { choices.note(chunk.prefix(2_000).text) }
        try files.put(in: package)
        return try? await BoardStore(url: package).load()
    }

    /// Earlier versions, the list of boards, and importing.
    static func history(_ choices: Choices, _ folder: URL) async throws {
        let root = folder.appending(path: "Library")
        let id = choices.uuid()
        let package = root.appending(path: "\(id.uuidString).anycolour")
        let versions = package.appending(path: "versions")
        try FileManager.default.createDirectory(at: versions, withIntermediateDirectories: true)
        for n in 0..<2 {
            var board = choices.board(atMost: 4)
            board.id = id
            let files = try PackageFiles(board, assets: [:])
            let info = BoardVersion(id: choices.uuid(), date: Date(timeIntervalSince1970: 1e9), itemCount: 1)
            var kept = Data(#"{"info":"#.utf8)
            kept += try JSONEncoder().encode(info) + Data(#","manifest":"#.utf8) + files.manifest + Data("}".utf8)
            try files.put(in: package)
            try (n == 0 ? choices.damagedFile(kept) : kept).put(at: versions.appending(path: "\(info.id).json"))
        }
        let list = #"{"boards":[{"id":"\#(id)","title":"a","favorite":false,"modified":5}],"folders":[]}"#
        let isWhole = !choices.once(in: 4)
        try (isWhole ? Data(list.utf8) : choices.damagedFile(Data(list.utf8))).put(
            at: root.appending(path: "library.json"))
        guard let library = try? Library(root: root) else {
            try require(!isWhole, "a list of boards was refused")
            return
        }
        _ = await library.boards(sortedBy: .title)
        _ = await library.search("word")
        for version in try await library.versions(of: id) {
            guard let board = try? await library.restore(version: version.id, of: id) else { continue }
            let current = try await library.open(id)
            try require(try Checks.same(current, board), "restoring a version gave another board")
        }
        let copy = try? await library.importPackage(at: package, folder: nil)
        if let copy { try Checks.canBeKept(copy, "as imported") }
    }

    // MARK: Settings

    static func settings(_ choices: Choices, _ folder: URL) throws {
        switch choices.below(4) {
        case 0: try handwriting(choices, folder)
        case 1: try textStyles(choices)
        case 2: try pens(choices)
        default: try insertStyles(choices)
        }
    }

    /// `nil` when the damage was noticed.
    private static func reread<T: Codable>(_ value: T, _ choices: Choices) throws -> T? {
        let bytes = try choices.damagedFile(JSONEncoder().encode(value))
        choices.note(bytes.text)
        return KeptFile.read(T.self, from: bytes)
    }

    private static func handwriting(_ choices: Choices, _ folder: URL) throws {
        var profile = WritingProfile()
        choices.several(upTo: 16) { _ in
            let ink = [choices.stroke()] + choices.several(upTo: 3) { _ in choices.stroke() }
            profile.learn(WrittenLine(strokes: ink, guesses: [choices.pick(["word", "ward", ""])]), says: "word")
        }
        guard var damaged = try reread(profile, choices) else { return }
        _ = (damaged.vocabulary, damaged.weakLetters)
        // As long as somebody pasting a page of text without a space might make it.
        if choices.once(in: 10) { damaged.learn(WrittenLine(strokes: [choices.stroke()], guesses: [long]), says: long) }
        _ = damaged.weakLetters
        let line = WrittenLine(strokes: [choices.stroke(), choices.stroke()], guesses: ["word"])
        _ = WritingReader(damaged).text(line)
        damaged.learn(line, says: choices.words())
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        do { try damaged.save(to: folder.appending(path: "Handwriting.json")) } catch {
            throw Broken("a handwriting profile that was read cannot be saved: \(error)")
        }
    }

    private static let long = String(repeating: "letters", count: 3_000)

    private static func textStyles(_ choices: Choices) throws {
        var book = TextStyleBook()
        choices.several(upTo: 4) { _ in book.save(choices.style(), as: choices.words()) }
        guard var damaged = try reread(book, choices) else { return }
        damaged.save(choices.style(), as: choices.words())
        for saved in damaged.saved {
            _ = damaged.name(of: saved.style)
            let editor = Editor(board: choices.board(atMost: 4))
            editor.selectAll()
            editor.setTextStyle { $0 = saved.style }
            try Checks.canBeKept(editor.board, "in a damaged text style")
            _ = drawn(editor.board)
        }
        do { _ = try JSONEncoder().encode(damaged) } catch { throw Broken("text styles cannot be saved: \(error)") }
    }

    private static func pens(_ choices: Choices) throws {
        var pens = PenSet()
        for kind in PenKind.allCases where choices.below(2) == 1 {
            pens.inkType = kind.rawValue
            pens.current.width = choices.number(1...40)
        }
        var favorites = FavoritePens()
        favorites.add(pens)
        if var kept = try reread(favorites, choices), let first = kept.all.last {
            kept.move(first.id, by: choices.below(20) - 10)
            try draw(on: Board(title: ""), with: .pen) { $0.pickUp(first) }
        }
        guard let damaged = try reread(pens, choices) else { return }
        try draw(on: choices.board(atMost: 2), with: .pen) { $0.pens = damaged }
    }

    private static func insertStyles(_ choices: Choices) throws {
        var styles = InsertStyles()
        choices.several(upTo: 6) { _ in styles.remember(choices.content(among: [], assets: [])) }
        guard let damaged = try reread(styles, choices) else { return }
        let tool = choices.pick([Tool.shape(.star), .sticky, .text, .connector(arrow: true)])
        try draw(on: choices.board(atMost: 2), with: tool) { $0.styles = damaged }
    }

    private static func draw(
        on board: Board, with tool: Tool, _ prepare: (CanvasController) -> Void
    ) throws {
        let controller = CanvasController(editor: Editor(board: board))
        prepare(controller)
        controller.tool = tool
        controller.pointerDown(at: .zero, time: 0)
        for i in 1...4 { controller.pointerMoved(to: Point(x: Double(i) * 40, y: Double(i) * 30), time: Double(i)) }
        controller.pointerUp(at: Point(x: 200, y: 150), time: 5)
        try Checks.canBeKept(controller.editor.board, "after drawing with damaged settings")
        _ = drawn(controller.editor.board)
    }

    static func drawn(_ board: Board) -> Data? { try? Exporter.png(board, longestSide: 200) }
}
