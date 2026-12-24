import Foundation

/// Names for files made from what people call their boards and folders.
public enum FileName {
    /// Longest name in bytes, leaving room for a number and an extension within the usual 255.
    private static let limit = 200
    /// What at least one of the Mac, Windows, and the services files are kept on refuses.
    /// `CharacterSet.controlCharacters` will not do: it has what holds a family of emoji together.
    private static let unsafe = CharacterSet(charactersIn: "/\\:*?\"<>|\u{7F}")
        .union(CharacterSet(charactersIn: "\u{0}"..."\u{1F}")).union(.newlines)
    private static let reserved = Set(
        ["con", "prn", "aux", "nul"] + (1...9).flatMap { ["com\($0)", "lpt\($0)"] })

    /// `title` without what a file name cannot hold, or `fallback` when nothing is left.
    public static func safe(_ title: String, or fallback: String) -> String {
        var name = title.components(separatedBy: unsafe).joined(separator: "-")
        // A dot in front hides a file; Windows drops dots and spaces at the end.
        while let first = name.first, first == "." || first.isWhitespace { name.removeFirst() }
        while name.utf8.count > limit { name.removeLast() }
        while let last = name.last, last == "." || last.isWhitespace { name.removeLast() }
        if name.allSatisfy({ $0 == "-" }) { return fallback }
        return reserved.contains(name.lowercased()) ? "\(name)-" : name
    }

    static func key(_ name: String) -> String { name.precomposedStringWithCanonicalMapping.lowercased() }
}

/// The names in use in one folder. Most disks take names that differ only in case, or in how an accent is
/// written, for the same.
public struct FileNames {
    private var taken: Set<String> = []

    public init() {
        // Starts with nothing taken.
    }

    /// `name`, or the first of "name 2", "name 3"… that is free with every one of `endings`.
    public mutating func claim(_ name: String, endings: [String] = [""]) -> String {
        var number = 1
        while true {
            let next = number == 1 ? name : "\(name) \(number)"
            let keys = endings.map { FileName.key(next + $0) }
            if taken.isDisjoint(with: keys) {
                taken.formUnion(keys)
                return next
            }
            number += 1
        }
    }
}

extension FileNames {
    /// Moments as the names of folders: they sort by date, and read the same in every language.
    static func stamp(_ date: Date) -> String {
        let format = Date.VerbatimFormatStyle(
            format: """
                \(year: .defaultDigits)-\(month: .twoDigits)-\(day: .twoDigits) at \
                \(hour: .twoDigits(clock: .twentyFourHour, hourCycle: .zeroBased)).\(minute: .twoDigits).\
                \(second: .twoDigits)
                """, locale: Locale(identifier: "en_US_POSIX"), timeZone: .current,
            calendar: Calendar(identifier: .gregorian))
        return date.formatted(format)
    }

    /// Makes a folder of its own in `parent`, whatever else is there.
    static func makeFolder(_ name: String, in parent: URL) throws -> URL {
        for number in 1...1_000 {
            let url = parent.appending(path: number == 1 ? name : "\(name) \(number)", directoryHint: .isDirectory)
            if mkdir(url.path, 0o755) == 0 { return url }
            guard errno == EEXIST else { throw WriteError.last }
        }
        throw WriteError.unavailable
    }
}
