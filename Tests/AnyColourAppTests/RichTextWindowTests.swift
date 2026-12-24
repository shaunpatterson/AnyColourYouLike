#if canImport(AppKit)
    @testable import AnyColourCanvas
    import AnyColourCore
    import AppKit
    import SwiftUI
    import Testing

    @testable import AnyColourUI

    /// The app in a window with one note on the board, typed into through the real text view.
    @MainActor
    private struct Desk {
        static let frame = Rect(x: 300, y: 200, width: 200, height: 200)
        let app: Harness
        let controller: CanvasController
        let id: UUID
        private let root = temporaryRoot()

        init(_ content: Item.Content) async throws {
            app = try Harness(root: root)
            await app.model.newBoard()
            controller = try #require(app.model.controller)
            _ = try await app.canvas()
            controller.viewport = Viewport()
            controller.editor.setShowsGrid(false)
            id = controller.editor.insert(content)
        }

        init(_ text: String) async throws { try await self.init(.sticky(Sticky(frame: Self.frame, text: text))) }

        var text: RichText { controller.editor.item(id)?.content.richText ?? RichText("") }

        func bold() -> [String] {
            text.spans.filter { $0.format.bold == true }.map {
                NSAttributedString(string: text.text).attributedSubstring(from: NSRange($0.range)).string
            }
        }

        private func find(_ view: NSView) -> RichTextNSView? {
            (view as? RichTextNSView) ?? view.subviews.lazy.compactMap(find).first
        }

        /// Opens the note for typing and waits for the text view to show it.
        func open() async throws -> RichTextNSView {
            controller.editingItem = id
            try await app.until("the text view is ready") {
                app.window.contentView.flatMap(find).map { $0.frame.width > 1 && $0.string == text.text } ?? false
            }
            return try #require(app.window.contentView.flatMap(find))
        }

        func type(_ words: String, in view: RichTextNSView) {
            view.insertText(words, replacementRange: NSRange(location: NSNotFound, length: 0))
        }

        func close() async {
            await app.close()
            try? FileManager.default.removeItem(at: root)
        }
    }

    /// Where lines start as drawn on the canvas.
    private func lineStarts(_ item: Item) -> [Int] {
        guard let rich = item.content.richText, let layout = TextLayout(rich, in: item.frame, centred: false) else {
            return []
        }
        return layout.lines.map { CTLineGetStringRange($0.line).location }
    }

    @MainActor @Suite(.oneWindow, .serialized)
    struct RichTextWindowTests {
        @Test func typingAndFormattingInPlace() async throws {
            let desk = try await Desk("one")
            let view = try await desk.open()
            #expect(desk.app.window.firstResponder === view, "ready to type at once")
            desk.type(" two", in: view)
            view.setSelectedRange(NSRange(location: 4, length: 3))
            desk.controller.setTextStyle { $0.bold = true }
            #expect(desk.text.text == "one two" && desk.bold() == ["two"])
            try await desk.app.until("the word is bold on screen") {
                let font = view.textStorage?.attribute(.font, at: 4, effectiveRange: nil) as? NSFont
                return font?.fontDescriptor.symbolicTraits.contains(.bold) == true
            }
            #expect(view.selectedRange() == NSRange(location: 4, length: 3), "formatting keeps the selection")
            // Letters typed after it look the same, on the board and on screen.
            view.setSelectedRange(NSRange(location: 7, length: 0))
            desk.type("s", in: view)
            #expect(desk.bold() == ["twos"])
            view.doCommand(by: #selector(NSResponder.cancelOperation(_:)))
            #expect(desk.controller.editingItem == nil)
            desk.controller.editor.undo()
            #expect(desk.text == RichText("one"))
            await desk.close()
        }

        @Test func wordsBeingComposedReachTheBoardWhenTheyAreDone() async throws {
            let desk = try await Desk("a")
            let view = try await desk.open()
            let anywhere = NSRange(location: NSNotFound, length: 0)
            view.setMarkedText("にほ", selectedRange: NSRange(location: 2, length: 0), replacementRange: anywhere)
            #expect(desk.text.text == "a")
            view.insertText("日本", replacementRange: view.markedRange())
            #expect(desk.text.text == "a日本")
            // Tapping elsewhere before the word is settled keeps what was there.
            view.setMarkedText("ご", selectedRange: NSRange(location: 1, length: 0), replacementRange: anywhere)
            desk.controller.editingItem = nil
            #expect(desk.text.text == "a日本ご")
            desk.controller.editor.undo()
            #expect(desk.text.text == "a")
            await desk.close()
        }

        @Test func listKeysAndChangesFromElsewhere() async throws {
            let desk = try await Desk("milk")
            let view = try await desk.open()
            desk.controller.setList(.checklist)
            view.doCommand(by: #selector(NSResponder.insertNewline(_:)))
            #expect(desk.text.text == "milk\n" && desk.text.line(1).list == .checklist)
            view.doCommand(by: #selector(NSResponder.insertTab(_:)))
            #expect(desk.text.line(1).level == 1)
            view.doCommand(by: #selector(NSResponder.insertBacktab(_:)))
            view.doCommand(by: #selector(NSResponder.deleteBackward(_:)))
            #expect(desk.text.text == "milk\n" && desk.text.line(1).list == .plain)
            view.doCommand(by: #selector(NSResponder.deleteBackward(_:)))
            #expect(desk.text.text == "milk")
            desk.controller.editor.setText("milk and eggs", of: desk.id)
            try await desk.app.until("the new words are shown") { view.string == "milk and eggs" }
            desk.type("!", in: view)
            #expect(desk.text.text == "milk! and eggs", "the cursor stays where it was")
            await desk.close()
        }

        @Test func aClickOnABoxTicksItOnTheCanvasAndWhileTyping() async throws {
            let desk = try await Desk("milk\neggs")
            desk.controller.setList(.checklist)
            desk.controller.editor.selection = []
            // The first line starts 8 points inside the note and is about 20 high.
            try await desk.app.drag([(315, 220)], clicks: 1)
            #expect(desk.text.line(0).checked == true && desk.text.line(1).checked != true)
            #expect(desk.controller.editingItem == nil && desk.controller.editor.selection.isEmpty)
            desk.controller.editor.undo()
            #expect(desk.text.line(0).checked != true)

            let view = try await desk.open()
            let place = view.convert(NSPoint(x: 7, y: 30), to: nil)
            let event = try #require(
                NSEvent.mouseEvent(
                    with: .leftMouseDown, location: place, modifierFlags: [], timestamp: 0,
                    windowNumber: desk.app.window.windowNumber, context: nil, eventNumber: 0, clickCount: 1,
                    pressure: 1))
            view.mouseDown(with: event)
            #expect(desk.text.line(1).checked == true && desk.text.line(0).checked != true)
            #expect(desk.controller.editingItem == desk.id, "ticking does not end the typing")
            await desk.close()
        }

        @Test(arguments: [0.75, 1, 2.5])
        func linesBreakWhileTypingWhereTheyDoOnTheCanvas(zoom: Double) async throws {
            let words = "The quick brown fox jumps over the lazy dog, and more words follow to fill the note"
            let desk = try await Desk(words)
            desk.controller.editor.updateText(of: desk.id) { rich in
                rich.restyle(4..<9) { $0.bold = true }
                rich.setList(.numbered, lines: 0...0)
            }
            let view = try await desk.open()
            desk.controller.viewport.zoom = zoom
            let width = 184 * zoom
            try await desk.app.until("the note is as big as on the canvas") { abs(view.frame.width - width) < 1 }
            let layout = try #require(view.layoutManager)
            var starts: [Int] = []
            var glyph = 0
            while glyph < layout.numberOfGlyphs {
                var line = NSRange()
                _ = layout.lineFragmentRect(forGlyphAt: glyph, effectiveRange: &line)
                starts.append(layout.characterIndexForGlyph(at: line.location))
                glyph = NSMaxRange(line)
            }
            let item = try #require(desk.controller.editor.item(desk.id))
            #expect(starts == lineStarts(item))
            await desk.close()
        }

        @Test(arguments: [1, 2.5], [TextStyle.Alignment.leading, .center])
        func datesAreWhereTheyAreOnTheCanvasWhileTyping(zoom: Double, alignment: TextStyle.Alignment) async throws {
            let desk = try await Desk("tea\nBook the train to Lisbon and back\n\ncall Ann")
            desk.controller.setList(.checklist)
            desk.controller.setTextStyle { $0.alignment = alignment }
            desk.controller.setDue(DueDate(year: 2_001, month: 9, day: 23), of: desk.controller.boxesInHand)
            let view = try await desk.open()
            desk.controller.viewport.zoom = zoom
            try await desk.app.until("the note is as big as on the canvas") {
                abs(view.frame.width - 184 * zoom) < 1 && view.text.dues.count == 4
            }
            let item = try #require(desk.controller.editor.item(desk.id))
            let layout = try #require(TextLayout(desk.text, in: item.frame, centred: false))
            #expect(layout.dues.count == 4)
            for (shown, drawn) in zip(view.text.dues, layout.dues) {
                let place = CGPoint(x: drawn.start.x - item.frame.x - 8, y: drawn.start.y - item.frame.y - 8)
                #expect(
                    abs(shown.start.x - place.x) < 1.5 && abs(shown.start.y - place.y) < 3, "\(shown.start) \(place)")
            }
            let last = try #require(view.text.dues.last)
            #expect(last.mark.box(at: last.start).maxY * zoom <= view.bounds.height, "the last is not cut off")
            await desk.close()
        }

        @Test func shapesAndTinyItemsCanBeTypedInToo() async throws {
            let shape = Shape(kind: .ellipse, frame: Desk.frame, text: "middle")
            let desk = try await Desk(.shape(shape))
            let view = try await desk.open()
            let canvas = try await desk.app.canvas()
            let centre = canvas.convert(NSPoint(x: view.bounds.midX, y: view.bounds.midY), from: view)
            #expect(abs(centre.x - 400) < 2 && abs(centre.y - 300) < 2, "text in a shape is typed in its middle")
            desk.controller.viewport.zoom = 0.1
            try await desk.app.until("the text is big enough to read") {
                let font = view.textStorage?.attribute(.font, at: 0, effectiveRange: nil) as? NSFont
                return font.map { $0.pointSize > 10 && $0.pointSize < 12 } ?? false
            }
            await desk.close()
        }
    }

    @MainActor @Suite(.oneWindow, .serialized)
    struct RichTextControlTests {
        @Test func theBarFormatsWhatIsSelected() async throws {
            let screen = try await Screen { TextFormatBar(controller: $1, panels: BoardPanels()) }
            let editor = screen.editor
            let id = editor.insert(.text(TextBox(frame: Desk.frame, text: "one two")))
            let controller = try #require(screen.model.controller)
            controller.editingItem = id
            controller.typing?.select(0..<3, in: "one two")
            try await screen.control("format-Bold").press()
            try await screen.control("format-Strikethrough").press()
            var text = try #require(editor.item(id)?.content.richText)
            #expect(text.styles(in: 0..<3).allSatisfy { $0.bold && $0.strikethrough == true })
            #expect(text.styles(in: 3..<7).allSatisfy { !$0.bold && $0.strikethrough != true })
            try await screen.control("format-Bold").press()
            text = try #require(editor.item(id)?.content.richText)
            #expect(text.styles(in: 0..<7).allSatisfy { !$0.bold })
            try await screen.control("textDone").press()
            #expect(controller.editingItem == nil)
            await screen.close()
        }

        @Test func theInspectorFormatsTheSelectedWordsAndSaysWhenPartsDiffer() async throws {
            let screen = try await Screen { InspectorView(model: $0, controller: $1, fingerDraws: .constant(true)) }
            let editor = screen.editor
            let id = editor.insert(.text(TextBox(frame: Desk.frame, text: "one two")))
            let controller = try #require(screen.model.controller)
            controller.editingItem = id
            controller.typing?.select(4..<7, in: "one two")
            try await screen.control("textSize").step(up: true)
            controller.editingItem = nil
            let text = try #require(editor.item(id)?.content.richText)
            #expect(text.styles(in: 0..<7).map(\.size) == [17, 19])
            #expect(SelectionValues(controller).text(\.size) == .mixed)
            #expect(SelectionValues(controller).lists == .one(.plain))
            await screen.close()
        }

        @Test func onlyWebAddressesInTheTextAreOffered() {
            let controller = CanvasController(editor: Editor(board: Board(title: "t")))
            let id = controller.editor.insert(.text(TextBox(frame: Desk.frame, text: "a b c")))
            controller.editor.updateText(of: id) { rich in
                rich.setLink("https://a.example/x", in: 0..<1)
                rich.setLink("file:///etc/passwd", in: 2..<3)
                rich.setLink("https://a.example/x", in: 4..<5)
            }
            #expect(TextLinkItems.links(controller).map(\.absoluteString) == ["https://a.example/x"])
        }

        @Test func voiceOverReadsAndTicksChecklists() throws {
            let controller = CanvasController(editor: Editor(board: Board(title: "t")))
            let id = controller.editor.insert(.sticky(Sticky(frame: Desk.frame, text: "To do\nmilk\neggs")))
            controller.editor.updateText(of: id) { rich in
                rich.setList(.checklist, lines: 1...2)
                rich.toggleCheck(line: 2)
            }
            func element() throws -> CanvasElement {
                try #require(CanvasElement.list(controller, size: CGSize(width: 900, height: 900), words: [:]).first)
            }
            #expect(try element().label == "Sticky note, To do, milk, not checked, eggs, checked")
            let tick = try #require(try element().actions.first { $0.name == "Check milk" })
            controller.editor.selection = []
            #expect(controller.perform(tick, on: id) && controller.editor.selection.isEmpty)
            #expect(try element().label == "Sticky note, To do, milk, checked, eggs, checked")
            #expect(
                try element().actions.map(\.name).suffix(4) == [
                    "Uncheck milk", "Uncheck eggs", "Choose due date of milk", "Choose due date of eggs",
                ])
            let ask = try #require(try element().actions.last)
            #expect(controller.perform(ask, on: id) && controller.dueRequest?.boxes == [CheckBox(item: id, line: 2)])
            let due = try #require(DueDate(year: 2_001, month: 9, day: 23))
            controller.setDue(due, of: [CheckBox(item: id, line: 2)])
            #expect(try element().label.hasSuffix("eggs, checked, due \(due.words)"))
        }
    }
#endif
