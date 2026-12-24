import AnyColourCore
import Foundation
import Testing

@testable import AnyColourUI

@MainActor
struct SavingTests {
    private func note(_ x: Double) -> Item.Content {
        .sticky(Sticky(frame: Rect(x: x, y: 0, width: 10, height: 10), text: "\(x)"))
    }

    private func saved(_ model: AppModel) async throws -> Int {
        try await model.library.open(try #require(model.openID)).items.count
    }

    @Test func aRushOfStrokesIsSavedTogetherAndTheFirstAtOnce() async throws {
        let root = temporaryRoot()
        defer { try? FileManager.default.removeItem(at: root) }
        let model = try AppModel(root: root)
        // So long that only being asked can end it.
        model.pace = SavePace(quiet: .seconds(600), longest: .seconds(900))
        await model.newBoard()
        let editor = try #require(model.editor)
        editor.insert(note(0))
        try await eventually("the first is saved") { model.savedRevision == editor.revision }
        #expect(try await saved(model) == 1)
        for x in 1...30 { editor.insert(note(Double(x))) }
        try await eventually("it waits for more") { model.resting != nil }
        #expect(try await saved(model) == 1)
        await model.flush()
        #expect(try await saved(model) == 31, "whoever asks does not wait")
    }

    @Test func nothingWaitsForLongEvenWhenTheChangesNeverStop() async throws {
        let root = temporaryRoot()
        defer { try? FileManager.default.removeItem(at: root) }
        let model = try AppModel(root: root)
        model.pace = SavePace(quiet: .seconds(600), longest: .milliseconds(50))
        await model.newBoard()
        let editor = try #require(model.editor)
        editor.insert(note(0))
        try await eventually("the first is saved") { model.savedRevision == editor.revision }
        editor.insert(note(1))
        try await eventually("the second is saved") { model.savedRevision == editor.revision }
        #expect(try await saved(model) == 2)
    }

    @Test func closingWhileWaitingLosesNothing() async throws {
        let root = temporaryRoot()
        defer { try? FileManager.default.removeItem(at: root) }
        let model = try AppModel(root: root)
        model.pace = SavePace(quiet: .seconds(600), longest: .seconds(900))
        await model.newBoard()
        let id = try #require(model.openID)
        for x in 0..<3 {
            model.editor?.insert(note(Double(x)))
            await Task.yield()
        }
        await model.newBoard()
        #expect(try await model.library.open(id).items.count == 3)
        await model.close()
    }
}
