import AnyColourCanvas
import AnyColourCore
import Foundation
import Testing

@testable import AnyColourUI

@MainActor
struct CoverQuestionTests {
    @Test func exportingAsksOnlyWhenThereAreCovers() async throws {
        let root = temporaryRoot()
        defer { try? FileManager.default.removeItem(at: root) }
        let model = try AppModel(root: root)
        await model.newBoard()
        let editor = try #require(model.editor)
        editor.insert(.text(TextBox(frame: Rect(x: 0, y: 0, width: 100, height: 60), text: "Paris")))
        #expect(await model.export(.svg, of: .board) != nil && !model.coverQuestion.isAsking)

        editor.coverSelection()
        func exported(_ choice: CoverChoice?) async throws -> String? {
            let task = Task { await model.export(.svg, of: .board) }
            try await eventually("it asks") { model.coverQuestion.isAsking }
            model.coverQuestion.reply(choice)
            return try await task.value.map { try String(contentsOf: $0.url, encoding: .utf8) }
        }
        #expect(try await exported(.covered)?.contains("Paris") == false)
        #expect(try await exported(.revealed)?.contains("Paris") == true)
        #expect(try await exported(nil) == nil && model.error == nil)
        await model.close()
    }
}
