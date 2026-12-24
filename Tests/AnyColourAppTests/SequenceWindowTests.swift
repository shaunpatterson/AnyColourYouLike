#if canImport(AppKit)
    import AnyColourCanvas
    import AnyColourCore
    import AppKit
    import SwiftUI
    import Testing

    @testable import AnyColourUI

    @MainActor @Suite(.oneWindow, .serialized)
    struct SequenceWindowTests {
        private func inSheet(_ name: String, _ app: Harness) -> Control? {
            app.window.attachedSheet?.contentView.flatMap { Control(node: $0).find(name) }
        }

        private func press(_ name: String, _ app: Harness) async throws {
            try await app.until("\(name) can be pressed") { inSheet(name, app)?.isEnabled == true }
            inSheet(name, app)?.press()
        }

        /// Names and words are all that is typed.
        @Test func aDiagramIsBuiltWithoutKnowingTheLanguage() async throws {
            let root = temporaryRoot()
            defer { try? FileManager.default.removeItem(at: root) }
            let app = try Harness(root: root)
            await app.model.newBoard()
            _ = try await app.canvas()
            let controller = try #require(app.model.controller)
            controller.askForSequence()
            try await app.until("the builder is open") { inSheet("newParticipants", app) != nil }
            let keys = Keyboard(window: try #require(app.window.attachedSheet))
            #expect(inSheet("sequenceDone", app)?.isEnabled == false)
            try await app.until("a name can be typed") { keys.window.firstResponder is NSText }
            try keys.type("Browser, Server")
            try keys.press(.carriageReturn)
            try await app.until("both take part") { inSheet("participant-Server", app) != nil }
            for (i, words) in ["Log in", "Welcome"].enumerated() {
                try await app.until("the next words can be typed") {
                    (keys.window.firstResponder as? NSText)?.string.isEmpty == true
                }
                try keys.type(words)
                try keys.press(.carriageReturn)
                try await app.until("step \(i + 1) is there") { inSheet("stepWords\(i + 1)", app) != nil }
            }
            try await press("addNote", app)
            try await app.until("the note is there") { inSheet("stepWords3", app) != nil }
            try await press("sequenceDone", app)
            try await app.until("the sheet is gone") { app.window.attachedSheet == nil }
            let frame = try #require(controller.editor.selectedSequence)
            let diagram = try #require(controller.editor.sequence(in: frame.id)).diagram
            #expect(
                diagram.steps.map(\.kind) == [
                    .message(.init(from: "Browser", to: "Server", words: "Log in")),
                    .message(.init(from: "Server", to: "Browser", words: "Welcome", isDashed: true)),
                    .note(.init(.over, of: ["Browser"])),
                ])
            controller.editor.undo()
            #expect(controller.editor.board.items.isEmpty)
            await app.close()
        }

        @Test func aDoubleClickOpensItAndTheTextFollowsTheSteps() async throws {
            let root = temporaryRoot()
            defer { try? FileManager.default.removeItem(at: root) }
            let app = try Harness(root: root)
            await app.model.newBoard()
            _ = try await app.canvas()
            let controller = try #require(app.model.controller)
            let frame = try #require(controller.editor.insert(.example, .spectrum, at: Point(x: 40, y: 60)))
            app.model.zoomToFit()
            let place = controller.viewport.toView(Point(x: 46, y: 66))
            try await app.drag([(place.x, place.y)], clicks: 1)
            try await app.drag([(place.x, place.y)], clicks: 2)
            try await app.until("the builder is open") { inSheet("sequenceText", app) != nil }
            #expect(inSheet("sequenceText", app)?.value.contains("actor User") == true)
            try await press("remove-Server", app)
            try await app.until("the text has no server") {
                inSheet("sequenceText", app)?.value.contains("Server") == false
            }
            try await press("sequenceUndo", app)
            try await app.until("the server is back") {
                inSheet("sequenceText", app)?.value.contains("Server") == true
            }
            try await press("sequenceNumbers", app)
            try await press("sequenceDone", app)
            try await app.until("the sheet is gone") { app.window.attachedSheet == nil }
            #expect(controller.editor.sequence(in: frame)?.diagram.numbering != nil)
            #expect(controller.editor.board.items.contains { $0.text == "1. Name and password" })
            await app.close()
        }
    }

    @MainActor
    struct SequenceSessionTests {
        private func session(_ text: String? = nil) throws -> SequenceSession {
            let controller = CanvasController(editor: Editor(board: Board(title: "t")))
            guard let text else {
                controller.askForSequence()
                return SequenceSession(try #require(controller.sequenceRequest))
            }
            let diagram = try #require(SequenceDiagram(text))
            let frame = try #require(controller.editor.insert(diagram, .ocean, at: .zero))
            controller.askForSequence(in: frame)
            return SequenceSession(try #require(controller.sequenceRequest))
        }

        @Test func stepsGoWhereTheLastOneWent() throws {
            let session = try session()
            #expect(!session.isReady && session.addMessage() == nil)
            session.addParticipants("A, B")
            session.addMessage()
            #expect(session.draft.from == "B" && session.draft.to == "A" && session.draft.isDashed)
            session.addBlock(.alt)
            session.draft.words = "in"
            session.addMessage()
            #expect(session.blockInUse?.block == .alt)
            session.addBranch()
            session.addMessage()
            session.leaveBlock()
            #expect(session.blockInUse == nil)
            session.addNote()
            let kinds = session.diagram.steps.map { step in
                switch step.kind {
                case .message: "m"
                case .open: "("
                case .branch: "|"
                case .close: ")"
                default: "n"
                }
            }
            #expect(kinds.joined() == "m(m|m)n" && session.isReady)
            session.goOn(after: session.diagram.steps[0].id)
            session.addNote()
            #expect(session.diagram.place(of: try #require(session.cursor)) == 1)
        }

        @Test func bothSidesSayTheSameAndErrorsHoldTheStepsBack() throws {
            let session = try session("sequenceDiagram\nA->>B: one\nB->>A: two")
            #expect(!session.hasChanges && session.theme == .ocean)
            let first = session.diagram.steps[0].id
            session.type("sequenceDiagram\nA->>B: one\nB->>C: two\n")
            #expect(session.diagram.participants.count == 3 && session.diagram.steps[0].id == first)
            #expect(session.text.hasSuffix("two\n"), "what is typed is left as it is")
            session.type("sequenceDiagram\nA->>B: one\nB->>C: two\noops")
            #expect(session.errors.map(\.line) == [4] && !session.isReady)
            session.remove(first)
            #expect(session.diagram.steps.count == 2, "the odd line would be lost")
            session.type("sequenceDiagram\nA->>B: one\nB->>C: two\n")
            session.remove(first)
            #expect(session.isReady && !session.text.contains("one") && session.text.contains("two"))
        }

        @Test func undoGoesBackByOneChangeOrOneSpellOfTyping() throws {
            let session = try session("sequenceDiagram\nA->>B: one")
            let step = session.diagram.steps[0]
            for words in ["o", "on", "once"] {
                session.set(.message(.init(from: "A", to: "B", words: words)), of: step.id, typing: true)
            }
            session.addNote()
            session.undo()
            #expect(session.text.contains("once") && session.canUndo)
            session.undo()
            #expect(session.text.contains("one") && !session.canUndo && !session.hasChanges)
        }

        @Test func theMenusFindIt() async throws {
            let root = temporaryRoot()
            defer { try? FileManager.default.removeItem(at: root) }
            let model = try AppModel(root: root)
            await model.newBoard()
            let controller = try #require(model.controller)
            let board = BoardContext(
                model: model, controller: controller, assistant: AssistantSession(), panels: BoardPanels())
            let insert = try #require(FoundCommand.matching("uml messages", on: board).first)
            #expect(insert.title == "Sequence Diagram…")
            insert.command.run()
            let request = try #require(controller.sequenceRequest)
            #expect(request.known == nil)
            controller.sequenceRequest = nil
            controller.answer(request, with: .example, .meadow, in: model.visibleRect)
            let edit = try #require(
                FoundCommand.matching("edit sequence", on: board).first { $0.title == "Edit Sequence Diagram…" })
            edit.command.run()
            #expect(controller.sequenceRequest?.known?.diagram == .example)
            await model.close()
        }

        @Test func voiceOverSaysWhoSaysItAndOpensTheBuilder() throws {
            let controller = CanvasController(editor: Editor(board: Board(title: "t")))
            controller.editor.insert(.example, .spectrum, at: Point(x: 20, y: 40))
            let all = CanvasElement.list(controller, size: CGSize(width: 1_200, height: 1_200), words: [:])
            let arrow = try #require(all.first { $0.label.contains("Is this right?") })
            #expect(arrow.label == "Arrow, Is this right?, from App to Server, in Signing In")
            #expect(arrow.actions.contains(.editSequence))
            #expect(controller.perform(.editSequence, on: arrow.id) && controller.sequenceRequest?.step != nil)
        }
    }
#endif
