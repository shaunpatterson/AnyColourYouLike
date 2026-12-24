#if canImport(AppKit)
    import AnyColourCore
    import AppKit
    import Testing

    @testable import AnyColourUI

    @MainActor @Suite(.oneWindow, .serialized)
    struct AppearanceTests {
        @Test func aBoardKeepsItsOwnAppearanceWhateverTheSystemDoes() async throws {
            let app = try Harness(root: temporaryRoot())
            await app.model.newBoard()
            let editor = try #require(app.model.editor)
            let canvas = try await app.canvas()
            func canvasIsDark() async throws -> Bool { try await app.pixel(605, 405).brightnessComponent < 0.5 }
            editor.setShowsGrid(false)
            for system in [NSAppearance.Name.aqua, .darkAqua] {
                app.window.appearance = NSAppearance(named: system)
                try await app.until("the canvas has heard") { canvas.effectiveAppearance.name == system }
                editor.setAppearance(nil)
                #expect(try await canvasIsDark() == (system == .darkAqua))
                editor.setAppearance(.light)
                #expect(try await !canvasIsDark())
                editor.setAppearance(.dark)
                #expect(try await canvasIsDark())
            }
            // A colour the person chose is never changed.
            editor.setBackground(.yellow)
            #expect(try await !canvasIsDark())
            await app.close()
        }

        @Test func theChoiceIsSavedAndOlderBoardsFollowTheSystem() async throws {
            let root = temporaryRoot()
            defer { try? FileManager.default.removeItem(at: root) }
            let model = try AppModel(root: root)
            await model.newBoard()
            let id = try #require(model.editor?.board.id)
            #expect(model.editor?.board.appearance == nil)
            model.editor?.setAppearance(.light)
            await model.close()
            await model.open(id)
            #expect(model.editor?.board.appearance == .light)
            await model.close()
        }
    }
#endif
