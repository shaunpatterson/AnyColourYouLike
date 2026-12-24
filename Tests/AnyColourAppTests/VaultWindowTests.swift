#if canImport(AppKit)
    import AnyColourCore
    import Foundation
    import SwiftUI
    import Testing

    @testable import AnyColourUI

    @MainActor @Suite(.oneWindow)
    struct VaultWindowTests {
        @Test func thePasswordSheetComesAndGoes() async throws {
            let harness = try Harness(root: temporaryRoot())
            for purpose in [VaultRequest.Purpose.open, .encrypt, .offer, .change] {
                let answer = Task {
                    await harness.model.vault.ask(purpose, title: "Payroll") { _ in throw VaultError.wrongPassword }
                }
                try await harness.until("the sheet is up") { harness.window.attachedSheet != nil }
                await harness.model.vault.submit("anything")
                #expect(harness.model.vault.problem != nil && harness.window.attachedSheet != nil)
                harness.model.vault.cancel()
                #expect(await answer.value == false)
                try await harness.until("the sheet is gone") { harness.window.attachedSheet == nil }
            }
            await harness.close()
        }

        /// The canvas keeps a picture of what it last drew, and the editor of everything on the board.
        @Test func closingALockedBoardLetsGoOfItsCanvas() async throws {
            let harness = try Harness(root: temporaryRoot())
            let model = harness.model
            await model.newBoard()
            let id = try #require(model.editor?.board.id)
            model.editor?.insert(.sticky(Sticky(frame: Rect(x: 0, y: 0, width: 80, height: 80), text: "salary")))
            try await model.encryptForTest(id)
            weak let canvas = try await harness.canvas()
            _ = try await harness.pixel(50, 50)
            weak let editor = model.editor
            #expect(canvas != nil && editor != nil)
            await model.closeIfLocked()
            try await harness.until("the canvas and the editor are gone") { canvas == nil && editor == nil }
            await harness.close()
        }

        @Test func theLockCommandsFollowTheStateOfTheBoard() async throws {
            struct State { var json, shown, hidden: String }
            let states = [
                State(json: "", shown: "lockBoard", hidden: "removeLock"),
                State(json: #","locked":true"#, shown: "removeLock", hidden: "changePassword"),
                State(json: #","locked":true,"encrypted":true"#, shown: "changePassword", hidden: "lockBoard"),
            ]
            for state in states {
                let json = #"{"id":"\#(UUID())","title":"b","favorite":false,"modified":0\#(state.json)}"#
                let info = try JSONDecoder().decode(BoardInfo.self, from: Data(json.utf8))
                let screen = try await Screen { model, _ in
                    VStack { LockItems(model: model, info: info) }
                }
                #expect(try await screen.control(state.shown).isEnabled)
                #expect(!screen.shows(state.hidden))
                await screen.close()
            }
        }
    }
#endif
