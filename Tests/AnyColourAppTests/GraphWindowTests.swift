#if canImport(AppKit)
    import AnyColourCanvas
    import AnyColourCore
    import AppKit
    import SwiftUI
    import Testing

    @testable import AnyColourUI

    @MainActor @Suite(.serialized)
    struct GraphWindowTests {
        private func openApp(_ root: URL) async throws -> (Harness, CanvasController) {
            let app = try Harness(root: root)
            await app.model.newBoard()
            _ = try await app.canvas()
            askForControls()
            return (app, try #require(app.model.controller))
        }

        private func inSheet(_ name: String, _ app: Harness) -> Control? {
            app.window.attachedSheet?.contentView.flatMap { Control(node: $0).find(name) }
        }

        private func press(_ name: String, _ app: Harness) async throws {
            try await app.until("\(name) can be pressed") { inSheet(name, app)?.isEnabled == true }
            inSheet(name, app)?.press()
        }

        @Test func aGraphIsTypedDrawnAndChangedWithADoubleClick() async throws {
            let root = temporaryRoot()
            defer { try? FileManager.default.removeItem(at: root) }
            let (app, controller) = try await openApp(root)
            let board = BoardContext(
                model: app.model, controller: controller, assistant: AssistantSession(), panels: BoardPanels())
            let insert = try #require(FoundCommand.matching("plot a function", on: board).first)
            #expect(insert.title == "Graph…")
            insert.command.run()
            try await app.until("the first formula can be typed") {
                app.window.attachedSheet?.firstResponder is NSTextView
            }
            let keys = Keyboard(window: try #require(app.window.attachedSheet))
            try keys.type("y = x^")
            try await app.until("it says what is wrong") {
                inSheet("Something is missing at the end.", app) != nil || inSheet("formulaProblem1", app) != nil
            }
            #expect(inSheet("graphDone", app)?.isEnabled == false)
            try keys.type("2")
            try await press("graphDone", app)
            try await app.until("the graph is on the board") { controller.editor.board.items.count == 1 }
            try await app.until("the sheet is gone") { app.window.attachedSheet == nil }
            let item = controller.editor.board.items[0]
            #expect(item.text == "y = x^2" && item.plot != nil && controller.editor.selection == [item.id])

            let middle = controller.viewport.toView(item.frame.center)
            try await app.drag([(middle.x, middle.y)], clicks: 1)
            try await app.drag([(middle.x, middle.y)], clicks: 2)
            try await press("addFormula", app)
            try await app.until("there is a second formula") { inSheet("formula2", app) != nil }
            let again = Keyboard(window: try #require(app.window.attachedSheet))
            try await app.until("it can be typed") {
                (app.window.attachedSheet?.firstResponder as? NSTextView)?.string.isEmpty == true
            }
            try again.type("x^2 + y^2 = 9")
            try await press("graphDone", app)
            try await app.until("both are drawn") { controller.editor.item(item.id)?.plot?.formulas.count == 2 }
            #expect(controller.editor.board.items.count == 1 && controller.editingItem == nil)
            controller.editor.undo()
            #expect(controller.editor.item(item.id) == item)
            await app.close()
        }

        @Test func theInspectorShowsTheFormulasAndOpensThem() async throws {
            let screen = try await Screen { InspectorView(model: $0, controller: $1, fingerDraws: .constant(true)) }
            let shape = Shape(Graph(x: GraphSpan(0, 5)), of: ["y = 3x"], in: Rect(x: 0, y: 0, width: 300, height: 200))
            let id = screen.editor.insert(.shape(shape))
            try await screen.control("editGraph").press()
            #expect(screen.model.controller?.graphRequest?.item == id)
            #expect(!screen.shows("Solve Sum") && !screen.shows("graphIt"))
            screen.editor.insert(
                .text(TextBox(frame: Rect(x: 0, y: 400, width: 90, height: 40), text: "y = 2x\nhello")))
            screen.model.controller?.graphRequest = nil
            try await screen.control("graphIt").press()
            try await eventually("it asks") { screen.model.controller?.graphRequest?.shape.formulas == ["y = 2x"] }
            #expect(screen.model.controller?.graphRequest?.item == nil)
            await screen.close()
        }

        @Test func wordsThatAreNoFormulaSaySo() async throws {
            let root = temporaryRoot()
            defer { try? FileManager.default.removeItem(at: root) }
            let model = try AppModel(root: root)
            await model.newBoard()
            await model.graphSelection()
            #expect(model.error?.hasPrefix("Select a formula") == true && model.controller?.graphRequest == nil)
            // Handwriting is read as well as it can be, and the rest is for the person to put right.
            for (read, shown) in [("Y = x2 + 1", "Y = x^2 + 1"), ("y = sln x", "y = sln x")] {
                model.writing.recognize = { strokes, _ in [WrittenLine(strokes: strokes, guesses: [read])] }
                model.editor?.addStroke(
                    Stroke(inkType: "com.apple.ink.pen", color: .black, createdAt: 0, randomSeed: 1, points: []))
                model.editor?.selectAll()
                await model.graphSelection()
                #expect(model.controller?.graphRequest?.shape.formulas == [shown])
            }
            await model.close()
        }

        @Test func voiceOverSaysTheFormulasAndWhatIsShown() throws {
            let controller = CanvasController(editor: Editor(board: Board(title: "t")))
            let shape = Shape(
                Graph(y: GraphSpan(-2, 2)), of: ["y = sin(x)", "y = 1"], in: Rect(x: 0, y: 0, width: 300, height: 200))
            let id = controller.editor.insert(.shape(shape))
            let element = try #require(
                CanvasElement.list(controller, size: CGSize(width: 800, height: 600), words: [:]).first)
            #expect(element.label == "Graph, y = sin(x), y = 1, x from −10 to 10, y from −2 to 2")
            #expect(element.actions.contains(.editGraph) && !element.actions.contains(.editText))
            #expect(controller.perform(.editGraph, on: id) && controller.graphRequest?.item == id)
        }
    }

    @MainActor
    struct GraphSessionTests {
        private func session(_ graph: Graph = Graph(), _ formulas: String...) throws -> GraphSession {
            let controller = CanvasController(editor: Editor(board: Board(title: "t")))
            let shape = Shape(graph, of: formulas, in: Rect(x: 0, y: 0, width: 480, height: 360))
            controller.askForGraph(in: controller.editor.insert(.shape(shape)))
            return GraphSession(try #require(controller.graphRequest))
        }

        @Test func nothingChangesUntilSomethingIsTyped() throws {
            let kept = Graph(x: GraphSpan(0, 5), colors: [nil, .black])
            let session = try session(kept, "y = x", "y = 2")
            #expect(session.graph == kept && session.formulas == ["y = x", "y = 2"] && session.isReady)
        }

        @Test func aCurveKeepsItsColorWhenAnotherGoes() throws {
            let session = try session(Graph(), "y = 1", "y = 2", "y = 3")
            session.remove(session.rows[0].id)
            #expect(session.graph.color(of: 0) == Graph().color(of: 1) && session.formulas == ["y = 2", "y = 3"])
            // The new one gets the color that is free.
            #expect(session.add() != nil && session.rows[2].color == Graph().color(of: 0))
            while session.add() != nil {}
            #expect(session.rows.count == Graph.curveLimit && Set(session.rows.map(\.color)).count == 6)
            session.rows.removeSubrange(1...)
            session.remove(session.rows[0].id)
            #expect(session.rows.count == 1, "there is always one to type in")
        }

        @Test func whatCannotBeDrawnYetIsLeftOutOfThePreview() throws {
            let session = try session(Graph(), "y = x", "y = mx")
            #expect(session.preview.formulas == ["y = x"] && !session.isReady)
            #expect(session.rows[1].problem?.contains("mx") == true)
            session.rows[1].text = "  "
            #expect(session.isReady && session.formulas == ["y = x"])
            session.rows[0].text = ""
            #expect(!session.isReady && session.rows[0].problem == nil)
        }

        @Test func aRangeBeginsWithWhatIsShownAndMayBeASum() throws {
            let session = try session(Graph(), "y = sin x")
            session.x.setAutomatic(false, showing: session.scale?.x)
            #expect(session.x.from == "−10" && session.x.to == "10" && session.isReady)
            (session.x.from, session.x.to) = ("-2pi", "2π")
            #expect(abs((session.graph.x?.to ?? 0) - 2 * .pi) < 1e-9 && session.graph.y == nil)
            for (from, to) in [("", "1"), ("x", "1"), ("2", "1"), ("1", "1"), ("0", "10^20"), ("1/0", "3")] {
                (session.x.from, session.x.to) = (from, to)
                #expect(session.x.problem != nil && !session.isReady, "\(from) to \(to)")
            }
            session.x.setAutomatic(true, showing: nil)
            #expect(session.isReady && session.graph.x == nil)
        }

        @Test func aRangeWithNothingInItSaysSo() throws {
            #expect(try session(Graph(), "sqrt(-1)").summary.hasPrefix("There is nothing to see here"))
            #expect(try session(Graph(), "x").summary == "Shows x from −10 to 10, y from −15 to 15.")
            #expect(try session(Graph()).summary.hasPrefix("Shows"))
        }
    }
#endif
