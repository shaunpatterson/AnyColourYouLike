#if canImport(AppKit)
    import AnyColourCore
    import Foundation
    import Testing

    @testable import AnyColourUI

    /// Notifications as the system would keep them, and somebody who answers when asked.
    @MainActor
    final class FakeReminders: ReminderCenter {
        var onOpen: ((ToDo.ID) -> Void)?
        var allows = true
        private(set) var asked = 0
        private(set) var reminders: [Reminder] = []
        private(set) var open: Set<ToDo.ID> = []
        private(set) var changes = 0

        func mayNotify(asking: Bool) async -> Bool {
            // As the real one, which waits for the person.
            await Task.yield()
            if asking { asked += 1 }
            return allows
        }

        func replace(with reminders: [Reminder], leaving open: Set<ToDo.ID>) async {
            await Task.yield()
            (self.reminders, self.open) = (reminders, open)
            changes += 1
        }
    }

    func checklistNote(_ x: Double, _ words: String...) -> Item.Content {
        var content = Item.Content.sticky(Sticky(frame: Rect(x: x, y: 0, width: 200, height: 200)))
        var rich = RichText(words.joined(separator: "\n"))
        rich.setList(.checklist, lines: 0...(words.count - 1))
        content.richText = rich
        return content
    }

    /// The app on a morning in New York, with one board to a list.
    @MainActor
    final class Diary {
        let root = temporaryRoot()
        let model: AppModel
        let reminders = FakeReminders()
        private let hand: Hand
        var now: Date {
            get { hand.time }
            set { hand.time = newValue }
        }

        /// The app may look at the clock for a moment after the test has ended.
        private final class Hand {
            var time: Date

            init(_ time: Date) { self.time = time }
        }

        init() throws {
            let time = Hand(try Date("2026-12-24T15:00:00Z", strategy: .iso8601))
            hand = time
            model = try AppModel(root: root)
            model.toDos.reminders.center = reminders
            var calendar = Calendar(identifier: .gregorian)
            calendar.timeZone = try #require(TimeZone(identifier: "America/New_York"))
            model.toDos.clock = WallClock(
                now: { time.time }, calendar: { calendar }, locale: { Locale(identifier: "en_US") })
            model.filter = .toDo
        }

        deinit { try? FileManager.default.removeItem(at: root) }

        /// Makes a board, which stays open.
        @discardableResult
        func board(_ title: String, _ items: Item.Content...) async throws -> UUID {
            await model.newBoard()
            let editor = try #require(model.editor)
            editor.rename(title)
            for item in items { editor.insert(item) }
            await model.flush()
            model.filter = .toDo
            return editor.board.id
        }

        /// What the list shows under each heading.
        func shown() async -> [String] {
            await model.toDos.update()
            return model.toDos.parts.flatMap { part in
                part.toDos.map { "\(part.id): \($0.words)\(model.toDos.isTicked($0) ? " ✓" : "")" }
            }
        }

        func toDo(_ words: String) async throws -> ToDo {
            await model.toDos.update()
            return try #require(model.toDos.parts.flatMap(\.toDos).first { $0.words == words })
        }

        func setDue(_ due: DueDate?, _ words: String) throws {
            let editor = try #require(model.editor)
            let line = try #require(editor.board.toDos.first { $0.words == words })
            editor.setDue(due, of: [line.id.box])
        }
    }

    func december(_ day: Int, minute: Int?) -> DueDate? { DueDate(year: 2_026, month: 12, day: day, minute: minute) }
#endif
