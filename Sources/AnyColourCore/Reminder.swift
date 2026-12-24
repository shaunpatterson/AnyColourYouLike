import Foundation

/// A notification about a line that is due.
public struct Reminder: Equatable, Sendable {
    /// The system keeps no more than 64 for an app, and drops the rest without a word.
    static let limit = 60
    /// When to say that something is due on a day, in minutes since midnight: 9 in the morning.
    public static let morning = 540

    public let toDo: ToDo.ID
    public let words: String
    public let boardTitle: String
    /// Year to minute in the Gregorian calendar, by the clock on the wall wherever that is.
    public let time: DateComponents

    /// The reminders to set for what is still to be done, soonest first.
    public static func plan(_ toDos: [ToDo], now: Date, calendar: Calendar) -> [Self] {
        var gregorian = Calendar(identifier: .gregorian)
        gregorian.timeZone = calendar.timeZone
        let times = toDos.compactMap { toDo -> (date: Date, toDo: ToDo)? in
            guard let due = toDo.due else { return nil }
            let date = due.reminder.date(in: calendar)
            return date > now ? (date, toDo) : nil
        }
        return times.sorted { $0.date < $1.date }.prefix(limit).map { date, toDo in
            // Read back from the moment, because a time the clocks skip would never come.
            var parts = gregorian.dateComponents([.year, .month, .day, .hour, .minute], from: date)
            parts.calendar = Calendar(identifier: .gregorian)
            return Self(toDo: toDo.id, words: toDo.words, boardTitle: toDo.boardTitle, time: parts)
        }
    }
}

private extension DueDate {
    var reminder: DueDate {
        minute == nil ? DueDate(year: year, month: month, day: day, minute: Reminder.morning) ?? self : self
    }
}
