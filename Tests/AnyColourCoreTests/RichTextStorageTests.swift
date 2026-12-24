import Foundation
import Testing

@testable import AnyColourCore

private let frame = Rect(x: 0, y: 0, width: 200, height: 200)

/// Every kind of formatting at once, on a sticky note.
private func formatted() -> Item.Content {
    var content = Item.Content.sticky(Sticky(frame: frame, text: "👩‍🚀 buy milk\ncafe\u{301}\nlast"))
    var rich = RichText("👩‍🚀 buy milk\ncafe\u{301}\nlast")
    rich.restyle(rich.range(of: "buy")) { style in
        (style.bold, style.italic, style.underline, style.strikethrough) = (true, true, true, true)
        (style.size, style.font, style.color, style.highlight) = (30, "Georgia", .red, .yellow)
    }
    rich.setLink("https://a.example/?q=1", in: rich.range(of: "milk"))
    rich.setList(.checklist, lines: 0...1)
    rich.indent(by: 2, lines: 1...1)
    rich.toggleCheck(line: 1)
    rich.setDue(DueDate(year: 2_026, month: 12, day: 24, minute: 570), line: 0)
    content.richText = rich
    return content
}

private func rich(_ board: Board, _ index: Int = 0) throws -> RichText {
    try #require(board.items[index].content.richText)
}

@Suite
struct RichTextStorageTests {
    private func load(_ manifest: String) async throws -> Board {
        let url = FileManager.default.temporaryDirectory.appending(path: "\(UUID()).anycolour")
        defer { try? FileManager.default.removeItem(at: url) }
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        try Data(manifest.utf8).write(to: url.appending(path: "manifest.json"))
        return try await BoardStore(url: url).load()
    }

    /// A board file holding one sticky note that says "hello", with `extra` among its fields.
    private func note(_ extra: String) async throws -> RichText {
        let board = try await load(
            """
            {"version":1,"id":"\(UUID())","title":"x","background":{"r":1,"g":1,"b":1,"a":1},"showsGrid":true,
            "scenes":[],"items":[{"id":"\(UUID())","locked":false,"content":{"sticky":{"_0":{
            "frame":{"x":0,"y":0,"width":9,"height":9},"text":"hello","color":{"r":1,"g":1,"b":0,"a":1}\(extra),
            "textStyle":{"size":17,"bold":false,"italic":false,"alignment":"leading","list":"bullet",
            "color":{"r":0,"g":0,"b":0,"a":1}}}}}}]}
            """)
        return try rich(board)
    }

    @Test func formattingSurvivesSavingAndLiveSharing() async throws {
        let board = Board(title: "t", items: [Item(content: formatted())])
        let url = FileManager.default.temporaryDirectory.appending(path: "\(UUID()).anycolour")
        defer { try? FileManager.default.removeItem(at: url) }
        try await BoardStore(url: url).save(board)
        #expect(try await BoardStore(url: url).load() == board)
        let guest = try Replica(joining: Replica(sharing: board))
        #expect(guest.shared.items == board.items)
        #expect(try rich(guest.shared).words { $0.highlight == .yellow } == ["buy"])
    }

    @Test func boardsFromBeforeFormattingStillOpen() async throws {
        let text = try await note("")
        #expect(text.text == "hello" && text.formatting == nil && text.lists == [.bullet])
    }

    @Test(arguments: [
        #""runs":[{"start":-9,"length":4000000000,"format":{"size":-40,"link":""}}]"#,
        #""runs":[{"start":3,"length":99,"format":{"size":999999999}},{"start":"x"},7,null]"#,
        #""runs":{"a":1},"lines":"none""#,
        #""lines":[{"list":"hologram"},{"indent":-4,"checked":true},{"list":"checklist","indent":99}]"#,
        #""runs":null,"lines":[null,[]]"#, "",
    ])
    func nonsenseInAStrangersFileLeavesThePlainTextReadable(formatting: String) async throws {
        let text = try await note(",\"formatting\":{\(formatting)}")
        #expect(text.text == "hello" && text.lineCount == 1 && text.line(0).level <= TextLine.deepest)
        for style in text.styles(in: 0..<text.length) { #expect((1...1_000).contains(style.size)) }
        #expect(text.links(in: 0..<5).isEmpty)
    }

    @Test func formattingOfTheWrongTypeAltogetherIsLeftOut() async throws {
        #expect(try await note(#","formatting":["bold"]"#).formatting == nil)
    }

    @Test func aGoodRunNextToABadOneIsKept() async throws {
        let runs = #"{"start":true},{"start":0,"length":2,"format":{"bold":true,"sparkle":3}}"#
        #expect(try await note(",\"formatting\":{\"runs\":[\(runs)]}").bold == ["he"])
    }

    @Test func formattingMadeOnOneDeviceMergesWithWorkOnAnother() async throws {
        let fixture = try SyncFixture()
        let (ipad, mac) = (try fixture.device("ipad"), try fixture.device("mac"))
        let id = try await ipad.newBoard("Plans", "a", "b")
        try await fixture.settle(ipad, mac)
        try await ipad.edit(id) { $0.items[0].content = formatted() }
        try await mac.edit(id) { $0.reword("b", "b from the Mac") }
        try await fixture.settle(ipad, mac)
        let board = try await mac.board(id)
        #expect(try await ipad.board(id) == board)
        #expect(board.items[0].content == formatted() && board.items[1].text == "b from the Mac")
        // Formatting alone, with the words unchanged, is a change too.
        try await mac.edit(id) { $0.items[0].content.richText?.toggleCheck(line: 0) }
        try await fixture.settle(ipad, mac)
        #expect(try rich(await ipad.board(id)).checks == [true, true, false])
    }

    @Test func ticksOnDifferentNotesMadeAtOnceAreBothKeptAndUndoneApart() throws {
        let start = Board(title: "t", items: [Item(content: formatted()), Item(content: formatted())])
        var a = Replica(sharing: start)
        var b = try Replica(joining: a)
        let mine = a.edit { $0.toggleCheck(line: 0, of: start.items[0].id) }
        let theirs = b.edit { $0.toggleCheck(line: 0, of: start.items[1].id) }
        try a.receive(theirs)
        try b.receive(mine)
        #expect(a.shared == b.shared)
        #expect(try rich(a.shared).checks[0] && rich(a.shared, 1).checks[0])
        try b.receive(a.edit { $0.undo() })
        #expect(try !rich(b.shared).checks[0] && rich(b.shared, 1).checks[0])
    }

    @Test func copiesDuplicatesAndPastedStylesKeepWhatBelongsToThem() throws {
        let editor = Editor(board: Board(title: "t", items: [Item(content: formatted())]))
        editor.selectAll()
        editor.copy()
        editor.paste()
        editor.duplicate()
        for index in 0..<3 { #expect(try rich(editor.board, index) == formatted().richText) }
        // The look of another item replaces the looks here, and not the links and ticks.
        let plain = editor.insert(.text(TextBox(frame: frame, text: "x", style: TextStyle(size: 50))))
        editor.copyStyle()
        editor.selection = [editor.board.items[0].id]
        editor.pasteStyle()
        let dressed = try rich(editor.board)
        #expect(dressed.styles(in: 0..<dressed.length).allSatisfy { $0 == TextStyle(size: 50) })
        #expect(dressed.links(in: 0..<dressed.length).count == 1 && dressed.checks == [false, true, false])
        #expect(editor.item(plain)?.text == "x")
    }

    @Test func notesMadeFromOthersStartWithoutTheirFormatting() throws {
        let controller = CanvasController(editor: Editor(board: Board(title: "t", items: [Item(content: formatted())])))
        guard case .sticky(let note) = formatted() else { return }
        controller.addNote(beside: note)
        #expect(try rich(controller.editor.board, 1) == RichText("", style: note.textStyle))
        controller.styles.remember(formatted())
        guard case .sticky(var next) = controller.styles.sticky.map(Item.Content.sticky) else { return }
        next.text = "buy bread"
        #expect(next.formatting == nil)
    }

    @Test func rewordingAnItemFromElsewhereKeepsWhatItCan() throws {
        let editor = Editor(board: Board(title: "t", items: [Item(content: formatted())]))
        editor.setText("👩‍🚀 now buy milk\ncafe\u{301}\nlast", of: editor.board.items[0].id)
        let text = try rich(editor.board)
        #expect(text.words(where: \.bold) == ["buy"] && text.checks == [false, true, false])
        editor.undo()
        #expect(editor.board.items[0].content == formatted())
    }

    @Test func listsAndColoursReachTablesAndSelectionsAlike() throws {
        let editor = Editor(board: Board(title: "t", items: [Item(content: formatted())]))
        let table = editor.insert(.table(Table(frame: frame, rows: 1, columns: 1)))
        editor.selectAll()
        editor.setList(.numbered)
        guard case .table(let cells) = editor.item(table)?.content else { return }
        #expect(cells.textStyle.list == .numbered)
        #expect(try rich(editor.board).lists == [.numbered, .numbered, .numbered])
        editor.setList(.checklist)
        #expect(editor.item(table)?.content == .table(cells), "a table has no checklists")
        editor.indentText(by: 1)
        #expect(try rich(editor.board).line(2).level == 1)
        let words = editor.insert(.text(TextBox(frame: frame, text: "one two")))
        editor.updateText(of: words) { $0.restyle(0..<3) { $0.color = .red } }
        editor.setColor(.blue)
        #expect(try rich(editor.board, 2).words { $0.color == .blue } == ["one two"])
    }
}
