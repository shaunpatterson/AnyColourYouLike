import AnyColourCore
import Foundation

/// The time and the calendar where the person is. Replaced in tests.
struct WallClock {
    var now: () -> Date = { .now }
    var calendar: () -> Calendar = { .current }
    var locale: () -> Locale = { .current }

    var today: DueDate { DueDate(now(), hasTime: false, in: calendar()) }

    /// The date or the time in full, in the person's own format.
    func words(date: Date.FormatStyle.DateStyle, time: Date.FormatStyle.TimeStyle) -> String {
        let own = calendar()
        return now().formatted(
            Date.FormatStyle(date: date, time: time, locale: locale(), calendar: own, timeZone: own.timeZone))
    }
}
