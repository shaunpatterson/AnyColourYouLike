#if canImport(AppKit)
    import AnyColourCanvas
    import AnyColourCore
    import AppKit
    import SwiftUI
    import Testing

    @testable import AnyColourUI

    @MainActor @Suite(.oneWindow, .serialized)
    struct KnowledgeWindowTests {
        private func withApp(_ body: @MainActor (Harness, CanvasController) async throws -> Void) async throws {
            let root = temporaryRoot()
            defer { try? FileManager.default.removeItem(at: root) }
            let app = try Harness(root: root)
            await app.model.newBoard()
            _ = try await app.canvas()
            try await body(app, #require(app.model.controller))
            await app.close()
        }

        private func type(_ text: String, _ controller: CanvasController, _ theme: MapTheme? = .all[0]) throws {
            controller.askForMap()
            let request = try #require(controller.mapRequest)
            controller.mapRequest = nil
            controller.answer(
                request, with: KnowledgeText(text), theme: theme, biggerHubs: false,
                in: Rect(x: 0, y: 0, width: 800, height: 600))
        }

        /// Everything with the mouse and the keyboard, from the handle to the words of the line and on to the next.
        @Test func aNodeIsDrawnOutNamedAndItsLineLabelled() async throws {
            try await withApp { @MainActor app, controller in
                try type("Main: Record", controller)
                let keyboard = Keyboard(window: app.window)
                let start = try #require(controller.linkHandles.last)
                try await app.mouse(.leftMouseDown, start.x, start.y)
                try await app.mouse(.leftMouseDragged, start.x + 60, start.y + 40)
                try await app.mouse(.leftMouseDragged, start.x + 160, start.y + 80)
                #expect(controller.linkPreview.count == 2, "the line and the node show while they are drawn")
                try await app.mouse(.leftMouseUp, start.x + 160, start.y + 80)
                let node = try #require(controller.editingItem)
                try await app.until("the name can be typed") { app.window.firstResponder is RichTextNSView }
                try keyboard.type("Chunk")
                try keyboard.press(.carriageReturn)
                try await app.until("the words of the line can be typed") {
                    app.window.firstResponder is NSTextView && !(app.window.firstResponder is RichTextNSView)
                }
                try keyboard.type("has")
                try keyboard.press(.carriageReturn)
                try await app.until("the new node is selected") {
                    controller.editingItem == nil && controller.editor.selection == [node]
                }
                #expect(controller.editor.item(node)?.text == "Chunk")
                #expect(controller.editor.board.items.map(\.text).sorted() == ["Chunk", "Record", "has"])
                try await app.until("the board has the keys") { app.window.firstResponder is CanvasNSView }
            }
        }

        /// Nothing is typed here: a field with the focus would take the keyboard from tests that run at the same time.
        @Test func theSheetShowsWhatIsWrongAndPutsTheMapOnTheBoard() async throws {
            try await withApp { @MainActor app, controller in
                askForControls()
                @MainActor
                func inSheet(_ name: String) -> Control? {
                    app.window.attachedSheet?.contentView.flatMap { Control(node: $0).find(name) }
                }
                controller.askForMap()
                try await app.until("the sheet is open") { inSheet("mapExample") != nil }
                #expect(inSheet("mapDone")?.isEnabled == false)
                inSheet("mapExample")?.press()
                try await app.until("it can be added") { inSheet("mapDone")?.isEnabled == true }
                inSheet("mapMark-Arrow")?.press()
                try await app.until("it says what is wrong") { inSheet("mapProblem") != nil }
                #expect(inSheet("mapDone")?.isEnabled == false)
                inSheet("Cancel")?.press()
                try await app.until("the sheet is gone") { app.window.attachedSheet == nil }
                #expect(controller.editor.board.items.isEmpty)

                controller.askForMap()
                try await app.until("the sheet is open again") { inSheet("mapExample") != nil }
                inSheet("mapExample")?.press()
                inSheet("mapTheme-Midnight")?.press()
                try await app.until("it can be added") { inSheet("mapDone")?.isEnabled == true }
                inSheet("mapDone")?.press()
                try await app.until("the map is on the board") { controller.editor.board.items.count == 8 }
                #expect(controller.editor.board.items.allSatisfy { $0.meta.mapPart?.theme == "midnight" })
                try await app.until("the sheet is gone") { app.window.attachedSheet == nil }
            }
        }

        @Test func everythingIsFoundByWhatPeopleCallIt() async throws {
            try await withApp { @MainActor app, controller in
                let board = BoardContext(
                    model: app.model, controller: controller, assistant: AssistantSession(), panels: BoardPanels())
                @MainActor
                func command(_ words: String) throws -> FoundCommand {
                    try #require(FoundCommand.matching(words, on: board).first)
                }
                try command("knowledge graph").command.run()
                #expect(controller.mapRequest?.draft.isNew == true)
                try type("A -> B", controller)
                try command("knowledge map sketch").command.run()
                #expect(controller.editor.board.items.allSatisfy { $0.meta.mapPart?.theme == "sketch" })
                try command("edit triples").command.run()
                #expect(controller.mapRequest?.draft.text.written == "A -> B")
            }
        }

        @Test func theInspectorChangesTheTheme() async throws {
            let screen = try await Screen { InspectorView(model: $0, controller: $1, fingerDraws: .constant(true)) }
            try type("A -> B", #require(screen.model.controller))
            try await screen.control("mapTheme-Candy").press()
            #expect(screen.editor.board.items.allSatisfy { $0.meta.mapPart?.theme == "candy" })
            await screen.close()
        }
    }

    @MainActor
    struct MapSessionTests {
        private func session(_ text: String = "") throws -> MapSession {
            let controller = CanvasController(editor: Editor(board: Board(title: "")))
            controller.askForMap()
            let session = MapSession(try #require(controller.mapRequest))
            session.text = text
            return session
        }

        @Test func aMarkGoesWhereTheCursorIs() throws {
            let session = try session("Ann ")
            var place = session.insert(.arrow, at: nil)
            #expect(session.text == "Ann -> " && place == session.text.endIndex)
            session.text += "Ben\nCy"
            let start = try #require(session.text.range(of: "Cy"))
            place = session.insert(.kind, at: start.upperBound..<start.upperBound)
            #expect(session.text == "Ann -> Ben\nMain: Cy" && session.text[place...] == "Cy")
            #expect(session.isReady && session.summary == "3 nodes and 1 line")
        }

        @Test func aLineThatMakesNoSenseYetIsLeftOutOfThePreview() throws {
            let session = try session("Ann -> Ben\nCy ->")
            #expect(session.result.nodes.count == 2 && !session.isReady)
            #expect(session.problems == ["Line 2: There is no name after the arrow."])
            session.text = " \n"
            #expect(!session.isReady && session.problems.isEmpty && session.result.isEmpty)
        }
    }
#endif
