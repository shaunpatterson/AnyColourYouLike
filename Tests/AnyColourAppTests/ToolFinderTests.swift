#if canImport(AppKit)
    import AnyColourCore
    import Foundation
    import SwiftUI
    import Testing

    @testable import AnyColourUI

    @MainActor @Suite(.serialized)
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
                for command in all {
                    let found = FoundCommand.matching(command.title, on: board)
                    #expect(found.contains { $0.id == command.id }, "\(command.title)")
                }
                #expect(Set(all.map(\.id)).count == all.count, "two commands cannot be told apart")
            }
        }

        @Test func everydayWordsBelongToCommandsThatExist() async throws {
            try await withBoard { board in
                let titles = Set(FoundCommand.all(board).map(\.title)).union(Self.onlyOnIPad)
                #expect(Set(EverydayWords.all.keys).subtracting(titles).isEmpty)
            }
        }

        @Test(arguments: [
            ("undo", "Undo"), ("print", "Print…"), ("line up left", "Align: Left"), ("circle", "Ellipse"),
            ("post-it", "Sticky Note"), ("rubber", "Erase"), ("mirror", "Flip Horizontal"),
            ("slideshow", "Present Scenes"), ("5 minutes", "Timer: 5 min"), ("dark mode", "Paper and Board Settings…"),
            ("spreadsheet", "Table"), ("star", "Star"), ("todo", "List: Checklist"), ("rocket", "🚀"),
            ("bigger font", "Size: Bigger"), ("icloud", "Sync Settings…"), ("fit", "Zoom to Fit"),
        ])
        func peopleFindWhatTheyMean(query: String, title: String) async throws {
            try await withBoard { board in
                // Something of each kind selected, so that what can be done is not hidden by what cannot.
                board.editor.insert(.sticky(Sticky(frame: Rect(x: 0, y: 0, width: 99, height: 99))))
                board.editor.insert(.sticky(Sticky(frame: Rect(x: 200, y: 0, width: 99, height: 99))))
                board.editor.selectAll()
                let found = FoundCommand.matching(query, on: board).prefix(3).map(\.title)
                #expect(found.contains(title), "\(query) found \(found)")
            }
        }

        @Test func whatCannotBeDoneNowComesLast() async throws {
            try await withBoard { board in
                let found = FoundCommand.matching("copy", on: board)
                let firstOff = found.firstIndex { !$0.command.isEnabled } ?? found.count
                #expect(!found[firstOff...].contains(where: \.command.isEnabled))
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
