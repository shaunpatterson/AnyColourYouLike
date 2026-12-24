import Foundation

/// When a checklist line is due: a day on the calendar, and perhaps a time on the clock on the wall.
///
/// It is not a moment, which would be another day somewhere else and another time once the clocks change. The day is
/// counted as in ISO 8601, whatever calendar the person uses, and shown in theirs.
public struct DueDate: Hashable, Sendable {
    private static let minutesInHour = 60
    private static let minutesInDay = 1_440
    private static let years = 1...9_999

    public let year, month, day: Int
    /// Minutes since midnight; `nil` is all day.
    public let minute: Int?

    /// `nil` if there is no such day or time.
    public init?(year: Int, month: Int, day: Int, minute: Int? = nil) {
        guard Self.years.contains(year), (1...12).contains(month), day > 0,
            day <= Self.days(inMonth: month, of: year), minute.map((0..<Self.minutesInDay).contains) ?? true
        else { return nil }
        (self.year, self.month, self.day, self.minute) = (year, month, day, minute)
    }

    /// The day `date` falls on where the person is, by the clock there if `hasTime`.
    public init(_ date: Date, hasTime: Bool, in calendar: Calendar) {
        let parts = Self.gregorian(calendar.timeZone)
            .dateComponents([.year, .month, .day, .hour, .minute], from: date)
        (year, month, day) = (parts.year ?? 1, parts.month ?? 1, parts.day ?? 1)
        minute = hasTime ? (parts.hour ?? 0) * Self.minutesInHour + (parts.minute ?? 0) : nil
    }

    private static func days(inMonth month: Int, of year: Int) -> Int {
        let isLeap = year.isMultiple(of: 4) && (!year.isMultiple(of: 100) || year.isMultiple(of: 400))
        switch month {
        case 2: return isLeap ? 29 : 28
        case 4, 6, 9, 11: return 30
        default: return 31
        }
    }

    private static func gregorian(_ zone: TimeZone) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        return calendar
    }

    /// The same without its time.
    public var wholeDay: Self { Self(self, minute: nil) }

    private init(_ day: Self, minute: Int?) {
        (year, month, self.day, self.minute) = (day.year, day.month, day.day, minute)
    }

    /// The day a number of days later.
    public func adding(days: Int) -> Self {
        let calendar = Self.gregorian(.gmt)
        let later = calendar.date(byAdding: .day, value: days, to: date(in: calendar)) ?? .distantFuture
        return Self(Self(later, hasTime: false, in: calendar), minute: minute)
    }

    /// The moment it comes round where the person is. A day begins at midnight, or as soon after as the clocks allow.
    public func date(in calendar: Calendar) -> Date {
        let parts = DateComponents(
            year: year, month: month, day: day, hour: (minute ?? 0) / Self.minutesInHour,
            minute: (minute ?? 0) % Self.minutesInHour)
        return Self.gregorian(calendar.timeZone).date(from: parts) ?? .distantFuture
    }

    /// Day and time as short as they can be said, with the year if it is not that of `today`.
    public func words(today: Self, calendar: Calendar, locale: Locale) -> String {
        // Worked out where the clocks never change, so that every time of day exists.
        var calendar = calendar
        calendar.timeZone = .gmt
        let own = date(in: calendar)
        var style = Date.FormatStyle(locale: locale, calendar: calendar, timeZone: .gmt).month(.abbreviated).day()
        let isThisYear = calendar.isDate(own, equalTo: today.date(in: calendar), toGranularity: .year)
        if !isThisYear { style = style.year() }
        if minute != nil { style = style.hour().minute() }
        return own.formatted(style)
    }

    /// The time alone, or `nil` for a whole day.
    public func timeWords(locale: Locale) -> String? {
        guard minute != nil else { return nil }
        let calendar = Self.gregorian(.gmt)
        return date(in: calendar)
            .formatted(Date.FormatStyle(locale: locale, calendar: calendar, timeZone: .gmt).hour().minute())
    }
}

extension DueDate: Comparable {
    /// A whole day comes before its hours.
    public static func < (a: Self, b: Self) -> Bool {
        (a.year, a.month, a.day, a.minute ?? -1) < (b.year, b.month, b.day, b.minute ?? -1)
    }
}

/// Stored as people write it down: `2026-12-24` or `2026-12-24T09:30`.
extension DueDate: Codable {
    public init(from decoder: any Decoder) throws {
        let container = try decoder.singleValueContainer()
        guard let found = Self(try container.decode(String.self)) else {
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Not a day")
        }
        self = found
    }

    init?(_ text: String) {
        let digits = text.split(separator: /[-T:]/).map(String.init)
        let numbers = digits.compactMap(Int.init)
        guard numbers.count == digits.count, numbers.count == 3 || numbers.count == 5 else { return nil }
        let hasTime = numbers.count == 5
        guard !hasTime || (0..<24).contains(numbers[3]) && (0..<Self.minutesInHour).contains(numbers[4]) else {
            return nil
        }
        self.init(
            year: numbers[0], month: numbers[1], day: numbers[2],
            minute: hasTime ? numbers[3] * Self.minutesInHour + numbers[4] : nil)
    }

    var text: String {
        let day = String(format: "%04d-%02d-%02d", year, month, day)
        guard let minute else { return day }
        return day + String(format: "T%02d:%02d", minute / Self.minutesInHour, minute % Self.minutesInHour)
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(text)
    }
}
