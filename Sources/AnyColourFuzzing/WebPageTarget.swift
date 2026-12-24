import AnyColourCanvas
import AnyColourCore
import Foundation

/// A web page of a board on which every text is a trap, and says which item it is from.
@MainActor
enum WebPageTarget {
    private static let sound = PackageFiles.name(of: Data("sound".utf8))

    static func webPage(_ choices: Choices, _ folder: URL) async throws {
        let picture = PackageFiles.name(of: Pictures.png)
        var board = choices.board(atMost: 10, assets: [picture, sound])
        for i in board.items.indices { mark(&board.items[i], choices) }
        board.title = choices.words() + choices.pick(traps)
        for i in board.scenes.indices { board.scenes[i].name = choices.pick(traps) }
        let editor = Editor(board: board)
        choices.several(upTo: 3) { _ in
            EditingSteps.select(on: editor, choices)
            editor.coverSelection()
        }
        board = editor.board
        var images = Artwork()
        images.add(Pictures.png, as: picture)
        let export = BoardExport(board.asItLooks, images: images, covers: .covered)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let file = folder.appending(path: "page.html")
        let clip = WebClip(type: choices.pick(["audio/mp4", "video/mp4\"><b>"]), data: Data("la la la".utf8))
        do {
            _ = try await export.webPage(to: file, files: [picture: Pictures.png], clips: [sound: clip]) { _ in }
        } catch let failure as Exporter.Failure {
            try require(board.items.isEmpty, "a board became no web page: \(failure)")
            return
        }
        let data = try Data(contentsOf: file)
        choices.note(data.text)
        let page = try PageCheck.check(data)
        try require(isSame(page.heading, board.title), "the page is called “\(page.heading)”")
        try hidesCovered(board, data.text)
    }

    /// Without spaces and what cannot be seen, which the page need not keep.
    private static func isSame(_ heading: String, _ title: String) -> Bool {
        func seen(_ text: String) -> [Unicode.Scalar] {
            text.unicodeScalars.filter {
                !$0.properties.isWhitespace && $0.properties.generalCategory != .control && $0.value != 0xFFFF
            }
        }
        let wanted = seen(title)
        return seen(heading) == (wanted.isEmpty ? Array("Board".unicodeScalars) : wanted)
    }

    // MARK: Covered words

    private static func hidesCovered(_ board: Board, _ page: String) throws {
        for (i, item) in board.items.enumerated() {
            // A frame's title is shown above whatever lies on the frame, on the board as well.
            guard !item.isContainer else { continue }
            let isCovered = board.items[(i + 1)...].contains { cover in
                cover.isCover && board.isVisible(cover) && overlap(cover.bounds, item.bounds)
            }
            guard isCovered || !board.isVisible(item) else { continue }
            let kind = Checks.kind(item)
            try require(!page.contains(token(item)), "what is hidden of a \(kind) is in the page")
        }
    }

    private static func overlap(_ a: Rect, _ b: Rect) -> Bool {
        let slack = 0.01
        return a.minX + slack < b.maxX && b.minX + slack < a.maxX && a.minY + slack < b.maxY && b.minY + slack < a.maxY
    }

    /// A word that is on the board only on this item.
    private static func token(_ item: Item) -> String { "q\(item.id.uuidString.filter { $0 != "-" })q" }

    // MARK: Traps

    private static let traps = [
        "", "</title></svg><script>x()</script>", "<img src=x onerror=x()>", "\" onload=\"x()", "' style='x",
        "]]><!--", "&lt;b&gt; & &nope;", "\u{0}\u{1}\u{FFFF}", "</script>", "é 日本 👩‍👩‍👧‍👦",
    ]

    private static func mark(_ item: inout Item, _ choices: Choices) {
        let words = token(item) + choices.pick(traps)
        let address = choices.pick([
            "https://example.com/?q=\"'><b>&", "javascript:x()", "data:text/html,x", " HTTP://a",
        ])
        if item.meta.link != nil { item.meta.link = address + token(item) }
        if item.meta.comment != nil { item.meta.comment = words }
        if var text = item.content.richText {
            text.setText(words, caret: nil)
            item.content.richText = text
        }
        switch item.content {
        case .shape(var shape) where choices.once(in: 6):
            shape.graph = Graph()
            item.content = .shape(shape)
        case .text(var box) where box.style.font != nil:
            box.style.font = "Fake', url(x)\"><b>"
            item.content = .text(box)
        case .connector(var line):
            line.label = words
            item.content = .connector(line)
        case .table(var table):
            table.cells[choices.below(table.cells.count)] = words
            item.content = .table(table)
        default: markCard(&item, words, address)
        }
    }

    private static func markCard(_ item: inout Item, _ words: String, _ address: String) {
        switch item.content {
        case .link(var card):
            (card.title, card.url) = (words, address + token(item))
            item.content = .link(card)
        case .file(var card):
            card.name = words
            item.content = .file(card)
        case .board(var card):
            card.title = words
            item.content = .board(card)
        default: break
        }
    }
}
