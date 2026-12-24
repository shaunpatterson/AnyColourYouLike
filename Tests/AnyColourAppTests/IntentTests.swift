#if canImport(AppKit)
    import AnyColourCanvas
    import AnyColourCore
    import AppIntents
    import Foundation
    import Testing

    @testable import AnyColourUI

    @MainActor
    struct IntentTests {
        @Test func shortcutsCreateAnnotateAndExportBoards() async throws {
            let root = temporaryRoot()
            defer { try? FileManager.default.removeItem(at: root) }
            let model = try AppModel(root: root)

            let create = CreateBoardIntent()
            // Outside Shortcuts nothing resolves dependencies, so each is handed the model the app registers.
            create.model = model
            create.name = "Ideas / 2027"
            let made = try #require(try await create.perform().value)
            #expect(made.name == "Ideas / 2027" && model.editor == nil, "a shortcut does not change the screen")

            let export = ExportBoardIntent()
            export.model = model
            export.board = made
            await #expect(throws: IntentFailure.emptyBoard) { _ = try await export.perform() }

            // Onto a closed board, one note under the other.
            let add = AddNoteIntent()
            add.model = model
            add.board = made
            add.text = "alpha"
            _ = try await add.perform()
            add.text = "beta"
            _ = try await add.perform()
            await model.open(made.id)
            let notes = try #require(model.editor?.board.items)
            #expect(notes.map(\.text) == ["alpha", "beta"])
            #expect(notes[1].frame.minY > notes[0].frame.maxY)

            // Onto the open board, which keeps it and saves it.
            add.text = "gamma"
            _ = try await add.perform()
            #expect(model.editor?.board.items.count == 3)
            await model.close()
            await model.open(made.id)
            #expect(model.editor?.board.items.map(\.text) == ["alpha", "beta", "gamma"])

            for closed in [false, true] {
                if closed { await model.close() }
                let file = try #require(try await export.perform().value)
                #expect(file.filename == "Ideas - 2027.pdf")
                #expect(try Data(contentsOf: try #require(file.fileURL)).starts(with: Data("%PDF".utf8)))
            }

            let query = BoardQuery()
            query.model = model
            #expect(await query.suggestedEntities().map(\.id) == [made.id])
            #expect(await query.entities(matching: "idea").map(\.name) == ["Ideas / 2027"])
            #expect(await query.entities(matching: "zebra").isEmpty)
            #expect(await query.entities(for: [made.id]).count == 1)

            try await refusals(model, create: create, add: add, export: export, board: made.id)
        }

        private func refusals(
            _ model: AppModel, create: CreateBoardIntent, add: AddNoteIntent, export: ExportBoardIntent, board: UUID
        ) async throws {
            create.name = " \n "
            await #expect(throws: IntentFailure.invalidTitle) { _ = try await create.perform() }
            add.text = String(repeating: "x", count: 4_001)
            await #expect(throws: IntentFailure.invalidText) { _ = try await add.perform() }
            add.text = "spy"

            // Locked: refused even while the owner has it open.
            await model.open(board)
            model.authenticate = { _ in true }
            await model.setLocked(board, true)
            await #expect(throws: IntentFailure.locked) { _ = try await add.perform() }
            await #expect(throws: IntentFailure.locked) { _ = try await export.perform() }
            #expect(model.editor?.board.items.count == 3)

            await model.delete(board)
            await #expect(throws: IntentFailure.missing) { _ = try await add.perform() }
            await #expect(throws: IntentFailure.missing) { _ = try await export.perform() }
        }
    }
#endif
