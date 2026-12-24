import Foundation
import Testing

@testable import AnyColourCore

/// Made-up handwriting: every letter has a shape of its own, drawn a little differently each time.
private struct Hand {
    var random: SeededRandom
    var wobble = 0.05

    init(seed: UInt64) { random = SeededRandom(seed: seed) }

    mutating func write(_ text: String, size: Double = 20, at origin: (Double, Double) = (0, 0)) -> [Stroke] {
        var x = origin.0
        var strokes: [Stroke] = []
        for word in text.split(separator: " ") {
            for letter in word {
                var glyph = SeededRandom(seed: UInt64(letter.lowercased().unicodeScalars.first?.value ?? 0) &* 7_919)
                let points = (0..<6).map { _ in
                    let place = (Double.random(in: 0...0.8, using: &glyph), Double.random(in: 0...1, using: &glyph))
                    return StrokePoint(
                        x: x + (place.0 + .random(in: -wobble...wobble, using: &random)) * size,
                        y: origin.1 + (place.1 + .random(in: -wobble...wobble, using: &random)) * size,
                        timeOffset: 0, width: 2, height: 2, opacity: 1, force: 1, azimuth: 0, altitude: 1,
                        secondaryScale: 1, threshold: 0)
                }
                strokes.append(
                    Stroke(inkType: "com.apple.ink.pen", color: .black, createdAt: 0, randomSeed: 1, points: points))
                x += size
            }
            x += size * 1.5
        }
        return strokes
    }
}

struct SeededRandom: RandomNumberGenerator {
    var state: UInt64
    init(seed: UInt64) { state = seed &+ 0x9E37_79B9_7F4A_7C15 }
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

/// Reads "test" as "tent" and everything else rightly, like a recogniser with one blind spot.
private func misread(_ text: String) -> String { text.replacingOccurrences(of: "test", with: "tent") }

private func practised(_ phrases: [String], hand: inout Hand, read: (String) -> String = misread) -> WritingProfile {
    var profile = WritingProfile()
    for phrase in phrases {
        profile.learn(WrittenLine(strokes: hand.write(phrase), guesses: [read(phrase)]), says: phrase)
    }
    return profile
}

private let round = ["this is a test", "a good test", "one more test", "this was good", "test it again"]

@Suite struct WritingReaderTests {
    @Test func aWordCorrectedInPracticeIsReadRightly() {
        var hand = Hand(seed: 1)
        let reader = WritingReader(practised(round, hand: &hand))
        #expect(reader.helps)
        #expect(reader.personalShare > reader.plainShare)
        // Written afresh, at another size and place.
        let line = WrittenLine(strokes: hand.write("a new test", size: 45, at: (300, -80)), guesses: ["a new tent."])
        let words = reader.read(line)
        #expect(words.map(\.text) == ["a", "new", "test."])
        #expect(words[2].personal)
        #expect(words[2].alternatives.first == "tent.")
    }

    @Test func aRightReadingOfAnUnpractisedWordIsLeftAlone() {
        var hand = Hand(seed: 2)
        let reader = WritingReader(practised(round, hand: &hand))
        for word in ["bridge", "kitchen", "velvet", "zebra", "quiet"] {
            let line = WrittenLine(strokes: hand.write(word), guesses: [word])
            #expect(reader.text(line) == word)
        }
    }

    @Test func samplesThatDoNotHelpChangeNothing() {
        var hand = Hand(seed: 3)
        // The recogniser is always right here, so there is nothing to gain.
        let reader = WritingReader(practised(round, hand: &hand) { $0 })
        #expect(!reader.helps)
        #expect(reader.plainShare == 1 && reader.personalShare == 1)
    }

    @Test func aHandfulOfSamplesIsNotTrusted() {
        var hand = Hand(seed: 4)
        #expect(!WritingReader(practised(["this is a test", "a good test"], hand: &hand)).helps)
        let empty = WritingReader(WritingProfile())
        #expect(!empty.helps)
        #expect(empty.text(WrittenLine(strokes: hand.write("hello"), guesses: ["hello"])) == "hello")
        #expect(empty.read(WrittenLine(strokes: [], guesses: [])).isEmpty)
    }

    @Test func otherGuessesAreOffered() {
        var hand = Hand(seed: 5)
        let line = WrittenLine(strokes: hand.write("a cat"), guesses: ["a cot", "a cat", "acat", "a cut"])
        #expect(WritingReader(WritingProfile()).read(line)[1].alternatives == ["cat", "cut"])
    }
}

@Suite struct WritingProfileTests {
    @Test func wordsAreCutAtTheWidestGaps() throws {
        var hand = Hand(seed: 6)
        let strokes = hand.write("this is a test")
        let words = try #require(WrittenLine.split(strokes.reversed(), into: 4))
        #expect(words.map(\.count) == [4, 2, 1, 4])
        #expect(WrittenLine.split(strokes, into: 40) == nil)
        #expect(WrittenLine.split([], into: 1) == nil)
    }

    /// Such as a page pasted without a space. Lining it up letter by letter took gigabytes.
    @Test func somethingFarTooLongToBeAWordSaysNothingAboutLetters() {
        var hand = Hand(seed: 7)
        var profile = practised(round, hand: &hand)
        let endless = String(repeating: "letters", count: 3_000)
        profile.learn(WrittenLine(strokes: hand.write("a"), guesses: [endless]), says: endless)
        #expect(profile.weakLetters == ["s"])
    }

    @Test func weakLettersComeFromRepeatedMistakes() {
        var hand = Hand(seed: 7)
        #expect(practised(round, hand: &hand).weakLetters == ["s"])
        #expect(practised(["a test"], hand: &hand).weakLetters.isEmpty)
    }

    @Test func aMissingOrExtraWordDoesNotShiftTheRest() {
        #expect(LetterMatch.pair(["one", "two", "three"], with: ["one", "three"]) == ["one", nil, "three"])
        #expect(LetterMatch.pair(["one", "three"], with: ["one", "two", "three"]) == ["one", "three"])
    }

    @Test func practiceDoesNotGrowWithoutLimit() {
        var hand = Hand(seed: 8)
        var profile = WritingProfile()
        for _ in 0..<20 { profile.learn(WrittenLine(strokes: hand.write("test"), guesses: ["tent"]), says: "test") }
        #expect(profile.samples.count == WritingProfile.perWordLimit)
    }

    @Test func theProfileSurvivesSaving() throws {
        var hand = Hand(seed: 9)
        var profile = practised(round, hand: &hand)
        profile.record(WritingScore(date: Date(timeIntervalSince1970: 1), words: 4, right: 3))
        let copy = try JSONDecoder().decode(WritingProfile.self, from: JSONEncoder().encode(profile))
        #expect(copy.samples.map(\.text) == profile.samples.map(\.text))
        #expect(copy.scores == profile.scores)
        #expect(WritingReader(copy).personalShare == WritingReader(profile).personalShare)
    }

    @Test func damagedInkIsIgnored() {
        var hand = Hand(seed: 10)
        var strokes = hand.write("test")
        for i in strokes.indices { strokes[i].points[0].x = .nan }
        #expect(WordShape([]) == nil)
        #expect(!WritingReader(WritingProfile()).read(WrittenLine(strokes: strokes, guesses: ["test"])).isEmpty)
    }
}

@Suite struct WritingPromptTests {
    @Test func aRoundHasNoRepeatsAndAimsAtWeakLetters() {
        var random = SeededRandom(seed: 11)
        let picked = WritingPrompts.pick(10, weak: ["z", "q"], using: &random)
        #expect(Set(picked).count == 10)
        #expect(picked.count { $0.contains("z") || $0.contains("q") } >= 5)
        #expect(WritingPrompts.pick(1_000, using: &random).count == WritingPrompts.phrases.count)
    }

    @Test func everyLetterIsPractised() {
        let letters = Set(WritingPrompts.phrases.joined())
        #expect("abcdefghijklmnopqrstuvwxyz".allSatisfy(letters.contains))
    }
}
