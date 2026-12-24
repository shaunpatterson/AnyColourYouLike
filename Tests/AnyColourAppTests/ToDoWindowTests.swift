#if canImport(AppKit)
    @testable import AnyColourCanvas
    import AnyColourCore
    import AppKit
    import SwiftUI
    import Testing

    @testable import AnyColourUI

    @MainActor @Suite(.oneWindow, .serialized)
    struct ToDoWindowTests {
        private let tomorrow = DueDate(.now, hasTime: false, in: .current).adding(days: 1)

        @Test func theListTicksAndOpensAndHasOneSwitchForReminders() async throws {
            let screen = try await Screen { model, _ in ToDoPage(model: model) }
            let (model, reminders) = (screen.model, FakeReminders())
            model.toDos.reminders.center = reminders
            screen.editor.insert(checklistNote(0, "milk", "eggs"))
            let milk = try #require(screen.editor.board.toDos.first)
            screen.editor.setDue(tomorrow, of: [milk.id.box])
            model.showToDos()
            #expect(try await screen.control("tick-milk").names.contains("Check milk"))
            try await screen.control("tick-milk").press()
            try await eventually("it is ticked on the board") { screen.editor.board.toDos.map(\.words) == ["eggs"] }
            _ = try await screen.control("Uncheck milk")
            try await screen.control("tick-milk").press()
            try await eventually("it is not") { screen.editor.board.toDos.count == 2 }

            #expect(reminders.asked == 0)
            try await screen.control("toDoReminders").press()
            try await eventually("there is a reminder") { reminders.reminders.map(\.words) == ["milk"] }
            screen.editor.selection = []
            try await screen.control("toDo-eggs").press()
            try await eventually("the note is selected") { !screen.editor.selection.isEmpty }
            await screen.close()
        }

        @Test func itIsARowOfTheLibraryBesideAnOpenBoard() async throws {
            let screen = try await Screen { model, _ in LibraryView(model: model) }
            screen.editor.insert(checklistNote(0, "milk"))
            #expect(!screen.shows("toDo-milk"))
            try await screen.control("toDo").press()
            _ = try await screen.control("toDo-milk")
            #expect(!screen.shows("board-Untitled"))
            // Looking for a board shows boards.
            screen.model.query = "Unt"
            _ = try await screen.control("board-Untitled")
            #expect(!screen.shows("toDo-milk"))
            await screen.close()
        }

        private func find(_ name: String, in window: NSWindow?) -> Control? {
            func search(_ control: Control) -> Control? {
                control.names.contains(name) ? control : control.children.lazy.compactMap(search).first
            }
            return window?.contentView.flatMap { search(Control(node: $0)) }
        }

        private struct Desk {
            let app: Harness
            let controller: CanvasController
            let id: UUID
        }

        /// The app in a window with a checklist open, whose first box is at 315, 220 on the canvas.
        private func window(_ root: URL) async throws -> Desk {
            let app = try Harness(root: root)
            await app.model.newBoard()
            let controller = try #require(app.model.controller)
            _ = try await app.canvas()
            controller.viewport = Viewport()
            var note = checklistNote(300, "milk", "eggs")
            if case .sticky(var sticky) = note {
                sticky.frame.y = 200
                note = .sticky(sticky)
            }
            return Desk(app: app, controller: controller, id: controller.editor.insert(note, select: false))
        }

        private func dues(_ controller: CanvasController, _ id: UUID) -> [DueDate?] {
            let rich = controller.editor.item(id)?.content.richText
            return rich.map { rich in rich.lineTexts.indices.map { rich.line($0).due } } ?? []
        }

        @Test func aBoxHasAMenuOfItsOwn() async throws {
            let root = temporaryRoot()
            defer { try? FileManager.default.removeItem(at: root) }
            let desk = try await window(root)
            let (app, controller, id) = (desk.app, desk.controller, desk.id)
            let canvas = try await app.canvas()
            func menu(_ x: Double, _ y: Double) throws -> NSMenu? {
                let place = canvas.convert(NSPoint(x: x, y: y), to: nil)
                let click = try #require(
                    NSEvent.mouseEvent(
                        with: .rightMouseDown, location: place, modifierFlags: [], timestamp: 0,
                        windowNumber: app.window.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1)
                )
                return canvas.menu(for: click)
            }
            func choose(_ title: String) throws {
                let list = try #require(try menu(315, 240))
                list.performActionForItem(at: list.indexOfItem(withTitle: title))
            }
            #expect(try menu(400, 300) == nil, "only a box has one")
            #expect(try menu(315, 240)?.item(withTitle: "Remove Due Date")?.isEnabled == false)
            try choose("Due Tomorrow")
            #expect(dues(controller, id) == [nil, tomorrow])
            #expect(try menu(315, 240)?.item(withTitle: "Due Tomorrow")?.state == .on)
            try choose("Check")
            #expect(controller.editor.board.toDos.map(\.words) == ["milk"])
            try choose("Remove Due Date")
            #expect(dues(controller, id) == [nil, nil])

            try choose("Choose Due Date…")
            try await app.until("the question is up") { find("dueDone", in: app.window.attachedSheet) != nil }
            find("dueDone", in: app.window.attachedSheet)?.press()
            try await app.until("today was offered") { dues(controller, id) == [nil, tomorrow.adding(days: -1)] }
            try await app.until("the question is gone") { app.window.attachedSheet == nil }
            await app.close()
        }

        @Test func aDateCanBeTypedIntoACellFromAMenu() async throws {
            let root = temporaryRoot()
            defer { try? FileManager.default.removeItem(at: root) }
            let desk = try await window(root)
            let (app, controller) = (desk.app, desk.controller)
            let frame = Rect(x: 300, y: 450, width: 300, height: 80)
            var table = Table(frame: frame, rows: 1, columns: 2)
            table.cells = ["On ", ""]
            let id = controller.editor.insert(.table(table))
            controller.editingItem = id
            try await app.until("the field is there") { find("textEditor", in: app.window) != nil }
            app.model.insertDate()
            try await app.until("the cell has the date") {
                guard case .table(let shown) = controller.editor.item(id)?.content else { return false }
                return shown.cells[0].count > 6 && shown.cells[0].contains("On") && shown.cells[1].isEmpty
            }
            #expect(controller.wordsForField == nil && controller.editor.board.items.count == 2)
            await app.close()
        }

        @Test func withNoBoardOpenTheListHasTheWholeWindow() async throws {
            let root = temporaryRoot()
            defer { try? FileManager.default.removeItem(at: root) }
            let app = try await window(root).app
            await app.model.close()
            app.model.showToDos()
            try await app.until("the list is shown") { app.window.title == "To Do" }
            await app.model.open(try #require(app.model.boards.first).id)
            try await app.until("the board is shown") { app.window.title == "Untitled" }
            await app.close()
        }
    }
#endif
