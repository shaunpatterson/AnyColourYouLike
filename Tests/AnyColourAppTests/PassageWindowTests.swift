#if canImport(AppKit)
    import AnyColourCanvas
    import AnyColourCore
    import AppKit
    import Testing

    @testable import AnyColourUI

    /// The app in a window, with a page of a PDF on the board.
    @MainActor
    private struct Desk {
        let root = temporaryRoot()
        let app: Harness
        let controller: CanvasController
        let page: UUID

        var model: AppModel { app.model }
        var editor: Editor { controller.editor }

        init() async throws {
            app = try Harness(root: root)
            askForControls()
            await app.model.newBoard()
            _ = try await app.canvas()
            let words = TextBox(
                frame: Rect(x: 0, y: 0, width: 300, height: 120), text: "The quick brown fox\njumps over the dog",
                style: TextStyle(size: 24))
            await app.model.insertFile(
                try await pdfData(
                    Board(title: "d", items: [Item(content: .text(words))], showsGrid: false), images: [:]))
            controller = try #require(app.model.controller)
            page = try #require(controller.editor.selection.first)
        }

        /// The middle of a word on screen, while the page is upright.
        func place(_ word: String) throws -> (Double, Double) {
            let item = try #require(editor.item(page))
            guard case .picture(let picture) = item.content, let file = model.images.pdf(picture.asset) else {
                throw Missing()
            }
            let box = try #require(file.words(ofPage: 1).words.first { $0.text == word }).box
            let spot = controller.viewport.toView(
                Point(
                    x: item.frame.x + box.midX * item.frame.width, y: item.frame.y + box.midY * item.frame.height))
            return (spot.x, spot.y)
        }

        struct Missing: Error {}

        func shows(_ name: String) -> Bool { control(name) != nil }

        private func control(_ name: String) -> Control? {
            app.window.contentView.flatMap { Control(node: $0).find(name) }
        }

        func press(_ name: String) async throws {
            try await app.until("\(name) is on screen") { control(name)?.isEnabled == true }
            try #require(control(name)).press()
        }

        func pick(_ from: String, _ to: String) async throws {
            try await app.drag([place(from), place(to)], clicks: 1)
        }

        func close() async {
            await app.close()
            try? FileManager.default.removeItem(at: root)
        }
    }

    @MainActor
    @Suite(.oneWindow, .serialized)
    struct PassageWindowTests {
        @Test
        func wordsArePickedWithTheMouseMarkedNotedAndFoundAgain() async throws {
            let desk = try await Desk()
            let (app, controller, editor) = (desk.app, desk.controller, desk.editor)
            try await desk.press("quickSelectText")
            try await app.until("words can be picked") { controller.isPickingWords }
            let before = try #require(editor.item(desk.page)).frame
            try await desk.pick("quick", "jumps")
            #expect(controller.passage?.text == "quick brown fox jumps")
            #expect(editor.item(desk.page)?.frame == before, "the page is not dragged along")

            let pasteboard = FakePasteboard()
            desk.model.copy(to: pasteboard)
            #expect(pasteboard.things == [.text("quick brown fox jumps")] && !pasteboard.holdsBoardItems)

            try await desk.press("passageHighlight")
            try await app.until("there is a highlight") { editor.board.items.count == 2 }
            try await desk.press("passageNote")
            try await app.until("there is a note") { editor.board.items.count == 3 }
            let note = try #require(editor.board.items.last)
            #expect(note.text == "quick brown fox jumps" && note.meta.source?.item == desk.page)
            // Above the "x" of "fox", inside the highlight.
            let fox = try desk.place("fox")
            let mark = try await app.pixel(fox.0, fox.1 - 9)
            #expect(mark.blueComponent < 0.8 && mark.redComponent > 0.95, "yellow")
            try await desk.press("passageDone")
            try await app.until("the bar has gone") { !desk.shows("passageDone") }

            // The page goes far away with its highlight.
            editor.select(desk.page)
            editor.move(by: Point(x: 3_000, y: 2_000))
            editor.selection = [note.id]
            try await desk.press("quickSource")
            #expect(controller.spotlight?.marks.count == 2)
            let found = try desk.place("fox")
            let shown = try await app.pixel(found.0, found.1 - 9)
            #expect(shown.greenComponent < mark.greenComponent - 0.05, "orange over yellow")
            try await app.until("it is shown only briefly") { controller.spotlight == nil }

            editor.selection = [desk.page]
            editor.delete()
            editor.selection = [note.id]
            desk.model.revealSelection()
            try await app.until("a page that is gone cannot be gone to") {
                desk.shows("quickDuplicate") && !desk.shows("quickSource")
            }
            await desk.close()
        }

        @Test
        func readingViewOffersNothingThatChangesTheBoard() async throws {
            let desk = try await Desk()
            let (app, controller, editor) = (desk.app, desk.controller, desk.editor)
            desk.model.togglePickingWords()
            try await desk.pick("The", "The")
            let note = try #require(controller.makeNoteFromPassage())
            controller.isReading = true
            let before = editor.board
            desk.model.togglePickingWords()
            try await app.until("the bar is there") { desk.shows("passageCopy") }
            try await desk.pick("quick", "quick")
            #expect(controller.passage?.text == "quick")
            #expect(!desk.shows("passageHighlight") && !desk.shows("passageNote"))
            try await desk.press("passageDone")
            try await app.until("words are no longer picked") { !controller.isPickingWords }

            let spot = controller.viewport.toView(try #require(editor.item(note)).frame.center)
            try await app.drag([(spot.x, spot.y)], clicks: 1)
            try await app.until("a click on the note goes to its words") { controller.spotlight != nil }
            #expect(editor.board == before)
            await desk.close()
        }

        @Test
        func voiceOverPicksWordsAndGoesToTheirPage() async throws {
            let desk = try await Desk()
            let (controller, editor) = (desk.controller, desk.editor)
            let canvas = try await desk.app.canvas()
            func actions(_ id: UUID) -> [CanvasElement.Action] {
                CanvasElement.list(controller, size: desk.model.viewSize, words: [:]).first { $0.id == id }?.actions
                    ?? []
            }
            #expect(actions(desk.page).map(\.name).contains("Select Text"))
            #expect(canvas.carryOut(.selectText, on: desk.page) && controller.isPickingWords)
            controller.stepPassage(forward: true, extending: true)
            controller.stepPassage(forward: true, extending: true)
            #expect(controller.passage?.text == "The quick")
            let note = try #require(controller.makeNoteFromPassage())
            let source = try #require(actions(note).first { $0.name == "Go to Source" })
            controller.viewport.pan(by: Point(x: 300, y: 0))
            #expect(canvas.carryOut(source, on: note) && controller.spotlight != nil)

            editor.selection = [desk.page]
            editor.coverSelection()
            #expect(!actions(desk.page).map(\.name).contains("Select Text"))
            editor.selection = [desk.page]
            #expect(!desk.model.canPickWords)
            await desk.close()
        }

        @Test
        func aPageWithoutWordsSaysSo() async throws {
            let root = temporaryRoot()
            defer { try? FileManager.default.removeItem(at: root) }
            let (model, _) = try await openBoard(root)
            let box = AnyColourCore.Shape(kind: .rectangle, frame: Rect(x: 0, y: 0, width: 90, height: 90))
            await model.insertFile(
                try await pdfData(Board(title: "d", items: [Item(content: .shape(box))]), images: [:]))
            #expect(model.canPickWords)
            model.togglePickingWords()
            #expect(model.error?.contains("no text") == true && model.controller?.isPickingWords == false)
            await model.close()
        }
    }
#endif
