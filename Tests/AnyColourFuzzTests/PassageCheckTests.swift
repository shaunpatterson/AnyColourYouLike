import AnyColourCore
import Testing

@testable import AnyColourFuzzing

/// The check that covered words stay covered guards what people hide, so it is tried with words that got out.
@MainActor
struct PassageCheckTests {
    /// The page says "0a 0b 0c" and, lower down, "4a 4b 0c".
    private let seen = ["0a", "0b", "4a", "4b", "0c"]

    @Test func theSameWordMayBeInSightSomewhereElse() {
        #expect(PassagesTarget.isMade("0a 0b … 4a 4b 0c", of: seen))
        #expect(PassagesTarget.isMade("4b0c", of: seen) && PassagesTarget.isMade("w10", of: ["w1", "w10"]))
    }

    @Test func aWordThatGotOutIsNoticed() {
        #expect(!PassagesTarget.isMade("0a 0b 0c 4a 4b 0c", of: seen), "though its twin is in sight")
        #expect(!PassagesTarget.isMade("0a 0b 0c … 4a", of: seen), "and though that is not among them")
        #expect(!PassagesTarget.isMade("0a secret", of: seen) && !PassagesTarget.isMade("0a", of: []))
    }

    @Test func aLineIsNoLongerThanItsWordsInSight() {
        let words = [0.0, 0.2].map { Rect(x: $0, y: 0, width: 0.1, height: 0.1) }
        #expect(PassagesTarget.isMade(words[0].union(words[1]), of: words))
        #expect(!PassagesTarget.isMade(words[0].union(words[1]), of: [words[0]]))
        #expect(!PassagesTarget.isMade(words[1], of: [words[0]]))
    }
}
