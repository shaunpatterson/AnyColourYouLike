import Foundation

/// Phrases to copy out in the handwriting gym. Between them they use every letter several times.
public enum WritingPrompts {
    public static let phrases = [
        "this is a test", "the quick brown fox", "jumps over the lazy dog", "buy milk and eggs", "call me tomorrow",
        "pack my box with jam", "five dozen large jugs", "what time is the meeting", "send the report by friday",
        "good morning everyone", "thank you very much", "next week we begin", "remember to lock up",
        "a quiet place to think", "the zebra crossed first", "just one more question", "how does this work",
        "bring your own lunch", "draw a line under it", "we can fix that later", "six black velvet gloves",
        "my favourite colour is blue", "turn left at the bridge", "write it down now", "keep the receipt",
        "extra copies for the team", "wax the old skis", "never give up hope", "the queen has arrived",
        "open the small window", "check the kitchen first", "zoom in a little", "it rained all night",
        "please leave a message", "today was a good day", "half past eleven", "you did really well",
        "find the missing piece", "books on the top shelf", "add more sugar please",
    ]

    /// `count` different phrases, leaning towards those with letters that are often misread.
    public static func pick(
        _ count: Int, weak: [Character] = [], using random: inout some RandomNumberGenerator
    ) -> [String] {
        let wanted = Set(weak)
        // The shuffle varies the choice; the sort is stable enough for equal scores to stay shuffled.
        let ranked = phrases.shuffled(using: &random).enumerated()
            .map { index, phrase in (phrase: phrase, order: index, hits: Set(phrase).intersection(wanted).count) }
            .sorted { ($1.hits, $0.order) < ($0.hits, $1.order) }
            .map(\.phrase)
        // Half aimed at weak letters, half whatever comes up, so a session never narrows to a few words.
        let aimed = weak.isEmpty ? [] : Array(ranked.prefix((count + 1) / 2))
        let rest = phrases.filter { !aimed.contains($0) }.shuffled(using: &random)
        return Array((aimed + rest).prefix(count)).shuffled(using: &random)
    }
}
