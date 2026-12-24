#if canImport(AppKit)
    import AnyColourCore
    import Foundation
    import Testing

    @testable import AnyColourUI

    @MainActor
    struct ReminderTests {
        @Test func remindersAreOffAndNobodyIsAskedUntilTheyAreTurnedOn() async throws {
            let diary = try Diary()
            let model = diary.model
            try await diary.board("Home", checklistNote(0, "milk", "eggs"))
            try diary.setDue(december(24, minute: 960), "milk")
            await model.flush()
            #expect(await diary.shown().count == 2)
            #expect(diary.reminders.asked == 0 && diary.reminders.changes == 0)

            await model.turnReminders(on: true)
            #expect(diary.reminders.asked == 1 && model.toDos.reminders.isOn)
            #expect(diary.reminders.reminders.map(\.words) == ["milk"])
            #expect(diary.reminders.reminders[0].boardTitle == "Home" && diary.reminders.reminders[0].time.hour == 16)

            // Also while the list is not on screen.
            model.filter = .all
            try diary.setDue(december(26, minute: nil), "eggs")
            await model.flush()
            try await eventually("the new date has a reminder") { diary.reminders.reminders.count == 2 }
            let milk = try #require(model.editor?.board.toDos.first)
            model.editor?.toggleCheck(line: milk.id.box.line, of: milk.id.box.item)
            await model.flush()
            try await eventually("what is done has none") { diary.reminders.reminders.map(\.words) == ["eggs"] }
            #expect(!diary.reminders.open.contains(milk.id))
            let changes = diary.reminders.changes
            await model.toDos.update()
            #expect(diary.reminders.changes == changes, "nothing new, nothing done")

            // Still on when the app starts again, without asking again.
            let again = try AppModel(root: diary.root)
            let center = FakeReminders()
            again.toDos.reminders.center = center
            await again.refresh()
            try await eventually("they are set again") { center.reminders.map(\.words) == ["eggs"] }
            #expect(center.asked == 0)

            await model.turnReminders(on: false)
            #expect(diary.reminders.reminders.isEmpty && !model.toDos.reminders.isOn)
            #expect(try !AppModel(root: diary.root).toDos.reminders.isOn)
        }

        @Test func aRefusalLeavesThemOffAndIsExplained() async throws {
            let diary = try Diary()
            diary.reminders.allows = false
            await diary.model.turnReminders(on: true)
            #expect(!diary.model.toDos.reminders.isOn && diary.model.toDos.reminders.isRefused)
            diary.reminders.allows = true
            await diary.model.turnReminders(on: true)
            #expect(diary.model.toDos.reminders.isOn && !diary.model.toDos.reminders.isRefused)
            // Taken back later in the system's settings.
            diary.reminders.allows = false
            await diary.model.toDos.update()
            #expect(diary.model.toDos.reminders.isRefused)
        }

        @Test func tappingANotificationOpensTheBoardAtTheLine() async throws {
            let diary = try Diary()
            let home = try await diary.board("Home", checklistNote(0, "milk"))
            let milk = try await diary.toDo("milk")
            await diary.model.close()
            diary.reminders.onOpen?(milk.id)
            try await eventually("the note is selected") { diary.model.editor?.selection == [milk.id.box.item] }
            #expect(diary.model.isOpen(home))
        }

        @Test func aProgramThatIsNotInstalledCannotNotify() async {
            #expect(await !SystemReminders().mayNotify(asking: true))
        }
    }

    @MainActor
    struct InsertDateTests {
        @Test func theDateAndTimeGoIntoTheWordsBeingTypedOrOnTheBoard() async throws {
            let diary = try Diary()
            let model = diary.model
            await model.newBoard()
            let controller = try #require(model.controller)
            model.insertDate()
            let made = try #require(controller.editor.selectedItems.first)
            #expect(made.text == "December 24, 2026")
            #expect(try #require(model.visibleRect).contains(made.frame.center))
            controller.editingItem = made.id
            controller.typing?.edited("At  on December 24, 2026", caret: 3)
            model.insertTime()
            #expect(
                controller.editor.item(made.id)?.text.replacing("\u{202F}", with: " ")
                    == "At 10:00 AM on December 24, 2026")
            #expect(controller.editor.board.items.count == 1)
        }
    }
#endif
