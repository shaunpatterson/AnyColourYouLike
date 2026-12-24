import Foundation

/// Finds commands by what people call them, which is often not what the menu says.
public enum CommandSearch {
    /// What there is to find a command by.
    public struct Entry: Equatable, Sendable {
        let title: [String]
        let words: [String]
        let place: [String]

        public init(title: String, words: String, place: String) {
            (self.title, self.words, self.place) = (split(title), split(words), split(place))
        }
    }

    /// The parts of a sentence that say nothing about which command is meant.
    private static let filler: Set = [
        "a", "add", "an", "can", "do", "how", "i", "in", "it", "make", "my", "of", "on", "the", "this", "to",
    ]
    /// In a shorter word one wrong letter makes another word.
    private static let shortestTypo = 4

    /// Which entries answer to every word of `query`, best first. Entries as good as each other keep their order.
    public static func matches(_ query: String, in entries: [Entry]) -> [Int] {
        let typed = split(query)
        let telling = typed.filter { !filler.contains($0) }
        let wanted = telling.isEmpty ? typed : telling
        guard !wanted.isEmpty else { return [] }
        return entries.enumerated().compactMap { index, entry in
            penalty(wanted, entry).map { (index, $0) }
        }
        .sorted { ($0.1, $0.0) < ($1.1, $1.0) }
        .map(\.0)
    }

    /// How far an entry is from what was typed, or `nil` when a word has nothing to do with it.
    private static func penalty(_ wanted: [String], _ entry: Entry) -> Int? {
        var total = 0
        for word in wanted {
            guard let one = penalty(word, entry) else { return nil }
            total += one
        }
        // "Lock" before "Unlock Everything Selected": the fewer words left over, the more likely it is meant.
        return total * 100 + max(0, entry.title.count - wanted.count) + (entry.title.first == wanted[0] ? 0 : 1)
    }

    private static func penalty(_ word: String, _ entry: Entry) -> Int? {
        if entry.title.contains(word) { return 0 }
        if entry.title.contains(where: { $0.hasPrefix(word) }) { return 1 }
        if entry.words.contains(word) { return 2 }
        if entry.words.contains(where: { $0.hasPrefix(word) }) { return 3 }
        if entry.place.contains(where: { $0.hasPrefix(word) }) { return 4 }
        guard word.count >= shortestTypo else { return nil }
        return (entry.title + entry.words).contains { isTypo(Array(word), of: Array($0)) } ? 5 : nil
    }

    /// Whether one letter was missed, added, changed, or swapped with the next. The word may be unfinished.
    private static func isTypo(_ typed: [Character], of word: [Character]) -> Bool {
        guard word.count >= typed.count - 1 else { return false }
        let same = zip(typed, word).prefix { $0 == $1 }.count
        func rest(_ letters: [Character], _ skipped: Int) -> ArraySlice<Character> { letters.dropFirst(same + skipped) }
        func fits(_ typedSkip: Int, _ wordSkip: Int) -> Bool {
            rest(word, wordSkip).starts(with: rest(typed, typedSkip))
        }
        let swapped =
            typed.count > same + 1 && word.count > same + 1 && typed[same] == word[same + 1]
            && typed[same + 1] == word[same]
        return fits(1, 0) || fits(0, 1) || fits(1, 1) || swapped && fits(2, 2)
    }

    private static func split(_ text: String) -> [String] {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: nil)
            .split { !$0.isLetter && !$0.isNumber && !$0.isEmoji }
            .map(String.init)
    }
}

private extension Character {
    /// Stickers are found by the sticker itself too.
    var isEmoji: Bool { unicodeScalars.contains(where: \.properties.isEmoji) }
}
