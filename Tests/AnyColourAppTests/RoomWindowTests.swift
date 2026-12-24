#if canImport(AppKit)
    import AnyColourCore
    import AppKit
    import SwiftUI
    import Testing

    @testable import AnyColourUI

    @MainActor @Suite(.oneWindow, .serialized)
    final class RoomWindowTests {
        private let root = temporaryRoot()

        deinit { try? FileManager.default.removeItem(at: root) }

        private func box(_ x: Double, _ y: Double) -> Rect { Rect(x: x, y: y, width: 100, height: 100) }

        private func isRed(_ color: NSColor) -> Bool { color.redComponent > 0.6 && color.greenComponent < 0.5 }

        /// The app with one note above another, and the second one's identifier.
        private func window() async throws -> (app: Harness, below: UUID) {
            let app = try Harness(root: root)
            await app.model.newBoard()
            _ = try await app.canvas()
            let controller = try #require(app.model.controller)
            controller.editor.setShowsGrid(false)
            controller.viewport = Viewport()
            controller.editor.insert(.sticky(Sticky(frame: box(300, 100), color: .red)))
            let below = controller.editor.insert(.sticky(Sticky(frame: box(300, 250), color: .red)))
            return (app, below)
        }

        @Test func aDragShowsWhatWillMoveAndMovesIt() async throws {
            let (app, below) = try await window()
            let controller = try #require(app.model.controller)
            let editor = controller.editor
            let before = editor.board
            editor.selection = []
            let plain = try await app.pixel(350, 300)
            controller.tool = .room
            try await app.mouse(.leftMouseDown, 600, 225)
            let marked = try await app.pixel(350, 300)
            #expect(marked.blueComponent > plain.blueComponent + 0.04, "it is marked before anything moves")
            #expect(try await app.pixel(350, 150).blueComponent < plain.blueComponent + 0.02, "what stays is not")
            let line = try await app.pixel(800, 225)
            #expect(line.redComponent > 0.8 && line.blueComponent < 0.5, "the line goes all the way across")
            #expect(editor.board == before)
            try await app.mouse(.leftMouseDragged, 600, 260)
            try await app.mouse(.leftMouseDragged, 602, 375)
            #expect(try await app.pixel(800, 300).blueComponent < 0.95, "the room made is shown")
            #expect(isRed(try await app.pixel(350, 450)))
            try await app.mouse(.leftMouseUp, 602, 375)
            #expect(editor.item(below)?.frame == box(300, 400))
            controller.tool = .select
            #expect(!isRed(try await app.pixel(350, 300)))
            #expect(isRed(try await app.pixel(350, 150)))
            editor.undo()
            #expect(editor.board == before)
            await app.close()
        }

        @Test func lettersAndArrowsWorkWithoutAMouse() async throws {
            let (app, below) = try await window()
            let controller = try #require(app.model.controller)
            controller.editor.selection = [below]
            controller.tool = .room
            try await app.press(.downArrow, .shift)
            #expect(controller.editor.item(below)?.frame == box(300, 290))
            try await app.press(.carriageReturn, [])
            #expect(controller.tool == .select)
            await app.close()
        }

        @Test func theBarSaysWhatWillMoveAndMovesItWithoutDragging() async throws {
            let screen = try await Screen { RoomBar(model: $0, controller: $1) }
            let (editor, controller) = (screen.editor, try #require(screen.model.controller))
            #expect(!screen.shows("roomStatus"))
            editor.insert(.sticky(Sticky(frame: box(0, 0), text: "Question")))
            let note = editor.insert(.sticky(Sticky(frame: box(0, 200), text: "Answer")))
            controller.tool = .room
            try await screen.expect(
                "roomStatus", shows: "1 thing moves, below the line. Next to the line: Sticky note, Answer")
            try await screen.control("roomMore").press()
            #expect(editor.item(note)?.frame == box(0, 240))
            for _ in 0..<4 { try await screen.control("roomLess").press() }
            #expect(editor.item(note)?.frame == box(0, 110) && controller.roomStop == .touching)
            try await screen.control("roomRight").press()
            #expect(controller.roomLine?.way == .right)
            try await screen.control("roomDown").press()
            controller.tool = .select
            editor.selection = [note]
            editor.setLocked(true)
            editor.selection = [note]
            controller.tool = .room
            try await screen.expect("roomStatus", shows: "Nothing to move below the line; 1 locked stays. ")
            try await screen.control("roomDone").press()
            #expect(controller.tool == .select)
            await screen.close()
        }

        @Test func whatACoverHidesIsNotSaid() async throws {
            let screen = try await Screen { RoomBar(model: $0, controller: $1) }
            let controller = try #require(screen.model.controller)
            let answer = screen.editor.insert(.sticky(Sticky(frame: box(0, 200), text: "Paris")))
            screen.editor.coverSelection()
            screen.editor.selection = [answer]
            controller.tool = .room
            #expect(!(try await screen.control("roomStatus").value.contains("Paris")))
            await screen.close()
        }
    }
#endif
