import Foundation
import Testing

@testable import AnyColourCore

/// A calendar on somebody's wall.
func calendar(_ zone: String, _ kind: Calendar.Identifier) throws -> Calendar {
    var there = Calendar(identifier: kind)
    there.timeZone = try #require(TimeZone(identifier: zone))
    return there
}

func moment(_ text: String) throws -> Date { try Date(text, strategy: .iso8601) }

private let zones = ["Pacific/Auckland", "America/Los_Angeles", "Asia/Kolkata", "UTC"]

@Suite
struct DueDateTests {
    @Test(arguments: zones)
    func aDayIsTheSameDayInEveryTimeZone(zone: String) throws {
        let there = try calendar(zone, .gregorian)
        let stored = try JSONEncoder().encode([
            try #require(DueDate("2026-12-24")), try #require(DueDate("2026-12-24T23:30")),
        ])
        for due in try JSONDecoder().decode([DueDate].self, from: stored) {
            #expect(there.dateComponents([.year, .month, .day], from: due.date(in: there)).day == 24)
            #expect(DueDate(due.date(in: there), hasTime: due.minute != nil, in: there) == due)
        }
    }

    @Test func theDayChosenIsTheOneOnThePersonsOwnCalendar() throws {
        // In Bangkok it is year 2569 of the Buddhist calendar, and already Christmas.
        let bangkok = try calendar("Asia/Bangkok", .buddhist)
        let date = try moment("2026-12-24T17:30:00Z")
        #expect(DueDate(date, hasTime: false, in: bangkok) == DueDate("2026-12-25"))
        #expect(
            DueDate(date, hasTime: true, in: try calendar("America/New_York", .gregorian))
                == DueDate("2026-12-24T12:30"))
    }

    @Test func aTimeOfDayFollowsTheClockOnTheWallWhenTheClocksChange() throws {
        let york = try calendar("America/New_York", .gregorian)
        // The clocks go forward in the night to 8 March 2026.
        for (day, utc) in [("2026-03-07T09:00", "2026-03-07T14:00:00Z"), ("2026-03-08T09:00", "2026-03-08T13:00:00Z")] {
            let due = try #require(DueDate(day))
            #expect(try due.date(in: york) == moment(utc))
        }
        let week = try #require(DueDate("2026-03-05T09:00")).adding(days: 7)
        #expect(week == DueDate("2026-03-12T09:00"))
        // Half past two does not exist that night. It is still the same day.
        let skipped = try #require(DueDate("2026-03-08T02:30"))
        #expect(DueDate(skipped.date(in: york), hasTime: false, in: york) == skipped.wholeDay)
        // Nor does midnight here.
        let paulo = try calendar("America/Sao_Paulo", .gregorian)
        let late = try #require(DueDate("2018-11-04"))
        #expect(DueDate(late.date(in: paulo), hasTime: false, in: paulo) == late)
    }

    @Test func daysThatDoNotExistAreRefused() {
        for text in [
            "2026-02-29", "2026-13-01", "2026-04-31", "0-1-1", "2026-12-24T24:00", "2026-12-24T10", "soon", "",
        ] {
            #expect(DueDate(text) == nil, "\(text)")
        }
        #expect(DueDate("2028-02-29") != nil && DueDate("2100-02-29") == nil && DueDate("2000-02-29") != nil)
        #expect(DueDate("2028-02-29")?.adding(days: 1) == DueDate("2028-03-01"))
    }

    @Test func itIsWrittenThePersonsWay() throws {
        let today = try #require(DueDate("2026-12-20"))
        let due = try #require(DueDate("2026-12-24T09:30"))
        func words(_ due: DueDate, _ locale: String) throws -> String {
            due.words(
                today: today, calendar: try calendar("Europe/Berlin", .gregorian), locale: Locale(identifier: locale)
            )
            // A narrow space comes before AM.
            .replacing("\u{202F}", with: " ")
        }
        #expect(try words(due, "en_US") == "Dec 24 at 9:30 AM" || words(due, "en_US") == "Dec 24, 9:30 AM")
        #expect(try words(due.wholeDay, "en_US") == "Dec 24" && words(due.wholeDay, "de_DE") == "24. Dez.")
        #expect(try words(#require(DueDate("2027-01-02")), "en_US") == "Jan 2, 2027")
        #expect(due.timeWords(locale: Locale(identifier: "de_DE")) == "09:30")
    }

    @Test(arguments: zones)
    func whatIsDueTodayIsOverdueAtMidnight(zone: String) throws {
        let there = try calendar(zone, .gregorian)
        let day = try #require(DueDate("2026-12-24"))
        let midnight = day.date(in: there)
        func parts(_ now: Date) -> [ToDo.Part] {
            let today = DueDate(now, hasTime: false, in: there)
            return ["2026-12-23", "2026-12-24", "2026-12-24T08:00", "2026-12-25T00:00"].map {
                toDo(due: $0).part(today: today)
            }
        }
        #expect(parts(midnight.addingTimeInterval(-1)) == [.today, .later, .later, .later])
        #expect(parts(midnight) == [.overdue, .today, .today, .later])
        let next = day.adding(days: 1).date(in: there)
        #expect(parts(next.addingTimeInterval(-1)) == [.overdue, .today, .today, .later])
        #expect(parts(next) == [.overdue, .overdue, .overdue, .today])
        #expect(toDo(due: nil).part(today: day) == .undated)
    }
}

private func toDo(due: String?) -> ToDo {
    ToDo(
        id: ToDo.Place(board: UUID(), box: CheckBox(item: UUID(), line: 0)), words: "call",
        due: due.flatMap(DueDate.init),
        boardTitle: "Home", depth: 0, isEditable: true)
}

@Suite
struct ReminderPlanTests {
    @Test func remindersComeAtTheTimeOrInTheMorningAndOnlyFromNowOn() throws {
        let york = try calendar("America/New_York", .buddhist)
        let now = try moment("2026-03-07T15:00:00Z")  // 10 in the morning
        let toDos = ["2026-03-08T02:30", "2026-03-09", "2026-03-07", "2026-03-07T10:01", nil, "2026-03-07T09:59"]
            .map(toDo)
        let plan = Reminder.plan(toDos, now: now, calendar: york)
        #expect(plan.map(\.toDo) == [toDos[3].id, toDos[0].id, toDos[1].id])
        // In the calendar the system is told of, with no time zone, so that it follows the person.
        #expect(plan.allSatisfy { $0.time.calendar?.identifier == .gregorian && $0.time.timeZone == nil })
        #expect(plan.map(\.time.year) == [2_026, 2_026, 2_026])
        // A time the clocks skip still comes round.
        #expect(plan.map(\.time.hour) == [10, 3, 9] && plan.map(\.time.minute) == [1, 30, 0])
    }

    @Test func theSoonestAreKeptWhenThereAreMoreThanTheSystemTakes() throws {
        let start = try #require(DueDate("2026-01-01"))
        let toDos = (1...100).reversed().map { toDo(due: start.adding(days: $0).text) }
        let plan = Reminder.plan(toDos, now: start.date(in: .current), calendar: .current)
        #expect(plan.count <= 64 && plan.first?.toDo == toDos.last?.id)
    }
}
