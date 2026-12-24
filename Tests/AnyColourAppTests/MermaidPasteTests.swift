#if canImport(AppKit)
    import AnyColourCore
    import Foundation
    import Testing

    @testable import AnyColourUI

    @MainActor
    struct MermaidPasteTests {
        @Test func aPastedFlowchartIsShapesAndLinesAndGoesBackAsText() async throws {
            let root = temporaryRoot()
            defer { try? FileManager.default.removeItem(at: root) }
            let model = try AppModel(root: root)
            await model.newBoard()
            let editor = try #require(model.editor)
            let board = FakePasteboard()
            board.things = [.text("```mermaid\nflowchart LR\nA[Idea] -->|try it| B{Works?}\n```")]
            await model.paste(from: board)
            #expect(editor.board.items.filter { !$0.isConnector }.map(\.text) == ["Idea", "Works?"])
            // The lines hold on to the shapes.
            let lines = editor.board.items.filter(\.isConnector)
            let line = try #require(lines.first)
            let idea = try #require(editor.board.items.first { $0.text == "Idea" })
            editor.selection = [idea.id]
            editor.move(by: Point(x: 0, y: 300))
            #expect(editor.item(line.id)?.content != line.content)
            editor.undo()

            editor.selection = Set(editor.board.items.map(\.id))
            await model.copyAsMermaid(to: board)
            guard case .text(let text) = board.things.first else {
                Issue.record("nothing was copied")
                return
            }
            #expect(text.contains(#"n1 -->|"try it"| n2"#), "\(text)")
            editor.undo()
            #expect(editor.board.items.isEmpty, "it came in one step")
            await model.copyAsMermaid(to: board)
            #expect(model.error?.contains("joined by lines") == true)

            await model.importDrawing(Data("graph TD\nA-->B-->C".utf8), fileExtension: "mmd")
            #expect(editor.board.items.count == 5)
        }
    }
#endif
