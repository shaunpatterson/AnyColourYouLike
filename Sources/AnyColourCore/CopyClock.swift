import Foundation

/// The time at one moment, and how the person writes it.
public struct CopyClock: Sendable {
    /// Two clocks are never quite the same.
    private static let slack: TimeInterval = 60
    private static let longest: TimeInterval = 100 * 366 * 24 * 60 * 60
    private static let (minute, hour) = (60, 3_600)
    /// Longer ago than this, a date says more.
    private static let countedDays = 30

    public var now: Date
    public var calendar: Calendar
    public var locale: Locale

    public init(now: Date, calendar: Calendar, locale: Locale) {
        (self.now, self.calendar, self.locale) = (now, calendar, locale)
    }

    /// `nil` for a date in the future or in antiquity, which only a clock that was wrong can have written.
    private func age(of date: Date) -> (seconds: Int, days: Int)? {
        let seconds = now.timeIntervalSince(date)
        guard (-Self.slack...Self.longest).contains(seconds) else { return nil }
        let days = calendar.dateComponents(
            [.day], from: calendar.startOfDay(for: min(date, now)), to: calendar.startOfDay(for: now)
        ).day
        return (Int(max(0, seconds)), max(0, days ?? 0))
    }

    /// "2 minutes ago". `nil` if the clock has been put back since.
    public func ago(_ date: Date) -> String? {
        guard let age = age(of: date) else { return nil }
        if age.seconds < Self.minute { return "just now" }
        if age.seconds < Self.hour { return "\(Self.count(age.seconds / Self.minute, "minute")) ago" }
        if age.days == 0 { return "\(Self.count(age.seconds / Self.hour, "hour")) ago" }
        return day(date)
    }

    /// "today at 14:10". `nil` if the clock has been put back since.
    public func day(_ date: Date) -> String? {
        guard let age = age(of: date) else { return nil }
        switch age.days {
        case 0: return "today at \(time(min(date, now)))"
        case 1: return "yesterday at \(time(date))"
        case ...Self.countedDays: return "\(age.days) days ago"
        default: return "on \(words(date, date: .long, time: .omitted))"
        }
    }

    /// "for 9 days", of something that has not happened since.
    func since(_ date: Date) -> String? {
        guard let age = age(of: date), let day = day(date) else { return nil }
        return age.days > 1 ? "for \(age.days) days" : "since \(day)"
    }

    /// Whole days between two dates; none if they are the wrong way round.
    func days(since date: Date) -> Int { age(of: date)?.days ?? 0 }

    private func time(_ date: Date) -> String { words(date, date: .omitted, time: .shortened) }

    private func words(
        _ value: Date, date: Date.FormatStyle.DateStyle, time: Date.FormatStyle.TimeStyle
    ) -> String {
        value.formatted(
            Date.FormatStyle(date: date, time: time, locale: locale, calendar: calendar, timeZone: calendar.timeZone))
    }

    static func count(_ number: Int, _ thing: String) -> String { "\(number) \(thing)\(number == 1 ? "" : "s")" }
}
