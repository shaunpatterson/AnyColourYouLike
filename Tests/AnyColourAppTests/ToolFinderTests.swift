#if canImport(AppKit)
    import AnyColourCore
    import Foundation
    import SwiftUI
    import Testing

    @testable import AnyColourUI

    @MainActor @Suite(.oneWindow, .serialized)
    struct ToolFinderTests {
        /// Commands only an iPad has.
        private static let onlyOnIPad: Set = ["Photo…", "Take Photo", "Scan Documents"]

        private func withBoard(_ body: (BoardContext) async throws -> Void) async throws {
            let root = temporaryRoot()
            defer { try? FileManager.default.removeItem(at: root) }
            let model = try AppModel(root: root)
            await model.newBoard()
            let controller = try #require(model.controller)
            try await body(
                BoardContext(
                    model: model, controller: controller, assistant: AssistantSession(), panels: BoardPanels()))
            await model.close()
        }

        @Test func everyCommandInEveryMenuIsFoundByItsOwnName() async throws {
            try await withBoard { board in
                let all = FoundCommand.all(board)
                #expect(all.count > 150)
                let entries = all.map(\.searchEntry)
                let lost = all.indices.filter { !CommandSearch.matches(all[$0].title, in: entries).contains($0) }
                #expect(lost.map { all[$0].title }.isEmpty)
                #expect(Set(all.map(\.id)).count == all.count, "two commands cannot be told apart")
            }
        }

        @Test func everydayWordsBelongToCommandsThatExist() async throws {
            try await withBoard { board in
                let titles = Set(FoundCommand.all(board).map(\.title)).union(Self.onlyOnIPad)
                #expect(Set(EverydayWords.all.keys).subtracting(titles).isEmpty)
            }
        }

        /// What people say, and what they mean by it.
        private static let phrases = [
            ("undo", "Undo"),
            ("blank", "New Board"),
            ("lecture", "New Board from Template…"),
            ("print", "Print…"),
            ("line up left", "Align: Left"),
            ("circle", "Ellipse"),
            ("post-it", "Sticky Note"),
            ("rubber", "Erase"),
            ("mirror", "Flip Horizontal"),
            ("slideshow", "Present Scenes"),
            ("5 minutes", "Timer: 5 min"),
            ("dark mode", "Paper and Board Settings…"),
            ("spreadsheet", "Table"),
            ("star", "Star"),
            ("todo", "List: Checklist"),
            ("rocket", "🚀"),
            ("bigger font", "Size: Bigger"),
            ("icloud", "Sync Settings…"),
            ("fit", "Zoom to Fit"),
            ("password", "Lock Board…"),
            ("organize", "Tidy Up"),
            ("website", "Show Web Page on Board"),
            ("someone without the app", "Export Web Page…"),
            ("html", "Export Web Page…"),
            ("to do", "To Do"),
            ("tasks", "To Do"),
            ("deadline", "List: Due Today"),
            ("today's date", "Insert Date"),
            ("clock", "Insert Time"),
            ("screen reader", "Show Outline"),
            ("reorder", "Outline: Move Earlier"),
            ("next connection", "Outline: Follow Line"),
            ("markdown", "Export Outline as Markdown…"),
            ("insert space", "Make Room"),
            ("push apart", "Make Room"),
            ("protractor", "Geometry Tools: Protractor"),
            ("angle", "Geometry Tools: Protractor"),
            ("set square", "Geometry Tools: Set Square 45°"),
            ("triangle", "Geometry Tools: Set Square 45°"),
            ("compass", "Geometry Tools: Compass"),
            ("safe", "Where Your Boards Are…"),
            ("obsidian", "Readable Copies…"),
            ("pdf copies", "Readable Copies…"),
            ("markdown folder", "Readable Copies…"),
            ("export all", "Export All…"),
            ("csv", "Paste as Sticky Notes"),
            ("paste list", "Paste as Sticky Notes"),
            ("rows", "Paste as Sticky Notes"),
        ]

        @Test func peopleFindWhatTheyMean() async throws {
            try await withBoard { board in
                // Something selected, so that what can be done is not hidden by what cannot.
                for x in [0.0, 200] {
                    board.editor.insert(.sticky(Sticky(frame: Rect(x: x, y: 0, width: 99, height: 99))))
                }
                board.editor.selectAll()
                board.model.clipboardHoldsWords = true
                for (query, title) in Self.phrases {
                    let found = FoundCommand.matching(query, on: board).prefix(3).map(\.title)
                    #expect(found.contains(title), "\(query) found \(found)")
                }
            }
        }

        @Test func whatCannotBeDoneNowComesLast() async throws {
            try await withBoard { board in
                let found = FoundCommand.matching("copy", on: board)
                let firstOff = found.firstIndex { !$0.command.isEnabled } ?? found.count
                let onAfterwards = found[firstOff...].filter(\.command.isEnabled)
                #expect(onAfterwards.isEmpty)
                #expect(found.contains { $0.title == "Duplicate" && !$0.command.isEnabled })
            }
        }

        @Test func choosingAToolRunsItAndCloses() async throws {
            let panels = BoardPanels()
            panels.findingTool = true
            let screen = try await Screen { model, controller in
                ToolFinder(
                    board: BoardContext(
                        model: model, controller: controller, assistant: AssistantSession(), panels: panels),
                    query: "sticky note")
            }
            try await screen.control("foundTool").press()
            #expect(screen.model.controller?.tool == .sticky)
            #expect(!panels.findingTool)
            await screen.close()
        }
    }
#endif
