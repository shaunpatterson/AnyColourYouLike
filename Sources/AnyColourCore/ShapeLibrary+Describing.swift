import Foundation

public extension ShapeLibrary {
    private enum Score {
        static let same = 1_000
        static let synonym = 900
        /// The shape's whole name is in the description: more words are a closer fit.
        static let named = 500
        static let implied = 400
        /// The description is part of a longer name.
        static let partial = 100
    }

    private static let named: [(entry: Entry, words: Set<String>)] = entries.map { ($0, Set(words(in: $0.name))) }
    private static let synonyms: [(words: Set<String>, names: Set<String>)] = synonymNames.map {
        (Set(words(in: $0.key)), Set($0.value))
    }

    /// Shapes that a description such as "a tall evergreen" may mean, best first.
    static func matches(for description: String) -> [Entry] {
        let asked = Set(words(in: description))
        guard !asked.isEmpty else { return [] }
        var implied: [String: Int] = [:]
        for (words, names) in synonyms where words.isSubset(of: asked) {
            let score = words == asked ? Score.synonym : Score.implied + words.count
            for name in names { implied[name] = max(score, implied[name] ?? 0) }
        }
        let scored = named.compactMap { entry, words -> (entry: Entry, score: Int)? in
            var score = implied[entry.name] ?? 0
            if words == asked {
                score = Score.same
            } else if words.isSubset(of: asked) {
                score = max(score, Score.named + words.count)
            } else if asked.isSubset(of: words) {
                score = max(score, Score.partial - words.count)
            }
            return score > 0 ? (entry, score) : nil
        }
        // A sort on the score alone could shuffle equals.
        return scored.enumerated().sorted { ($1.element.score, $0.offset) < ($0.element.score, $1.offset) }
            .map(\.element.entry)
    }

    /// The telling words of a description or name, each in its simplest form.
    private static func words(in text: String) -> [String] {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
            .split { !$0.isLetter && !$0.isNumber }
            .map { word in
                let plain = singular(String(word))
                return sameWords[plain] ?? plain
            }
            .filter { !fillers.contains($0) }
    }

    private static func singular(_ word: String) -> String {
        guard word.count > 3, word.hasSuffix("s"), !word.hasSuffix("ss"), !word.hasSuffix("us"), !word.hasSuffix("is")
        else { return word }
        if word.hasSuffix("ies") { return word.dropLast(3) + "y" }
        if ["ches", "shes", "xes", "sses"].contains(where: word.hasSuffix) { return String(word.dropLast(2)) }
        return String(word.dropLast())
    }
}
