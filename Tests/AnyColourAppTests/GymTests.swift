import AnyColourCore
import Foundation
import Testing

@testable import AnyColourUI

/// One zigzag per letter, its shape set by the letter, with gaps between words.
private func write(_ text: String, seed: Double = 0) -> [Stroke] {
    var x = 0.0
    var strokes: [Stroke] = []
    for word in text.split(separator: " ") {
        for letter in word.unicodeScalars {
            let code = Double(letter.value)
            var points: [StrokePoint] = []
            for i in 0..<6 {
                let t = Double(i)
                let px: Double = x + abs(sin(code * (t + 1))) * 15 + sin(seed + t) * 0.4
                let py: Double = abs(cos(code * (t + 2))) * 20 + cos(seed + t) * 0.4
                points.append(
                    StrokePoint(
                        x: px, y: py, timeOffset: 0, width: 2, height: 2, opacity: 1, force: 1, azimuth: 0,
                        altitude: 1, secondaryScale: 1, threshold: 0))
            }
            strokes.append(
                Stroke(inkType: "com.apple.ink.pen", color: .black, createdAt: 0, randomSeed: 1, points: points))
            x += 20
        }
        x += 30
    }
    return strokes
}

@MainActor
@Suite struct GymTests {
    private let root = URL.temporaryDirectory.appending(path: "gym-\(UUID().uuidString)")
    private let phrases = ["this is a test", "a good test", "one more test", "this was good", "test it again"]

    private var file: URL { root.appending(path: "Handwriting.json") }

    init() throws { try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true) }

    /// A coach whose recogniser says whatever `reading` holds.
    private func coach(_ reading: Reading) -> WritingCoach {
        let coach = WritingCoach(url: file)
        coach.recognize = { strokes, _ in [WrittenLine(strokes: strokes, guesses: [reading.text])] }
        return coach
    }

    private final class Reading { var text = "" }

    private func practise(_ session: GymSession, _ reading: Reading) async {
        session.begin(phrases)
        for (index, phrase) in phrases.enumerated() {
            #expect(session.phrase == phrase)
            reading.text = phrase.replacingOccurrences(of: "test", with: "tent")
            session.strokes = write(phrase, seed: Double(index))
            await session.keepCopy()
        }
    }

    @Test func practiceThenMarkingImprovesTheReading() async throws {
        let reading = Reading()
        let session = GymSession(coach: coach(reading))
        await practise(session, reading)
        #expect(session.step == .writing)
        #expect(session.coach.reader.helps)

        // Read rightly although the recogniser still says "tent".
        reading.text = "this is my tent"
        session.strokes = write("this is my test", seed: 9)
        await session.mark()
        #expect(session.lines.first?.text == "this is my test")

        // The writer meant something else in one place.
        session.lines[0].words[2] = ReadWord(text: "our")
        await session.save()
        #expect(session.step == .finished)
        #expect(session.score?.words == 4 && session.score?.right == 3)
        #expect(session.coach.profile.samples.contains { $0.text == "our" && $0.reading == "my" })

        // A later launch knows it all.
        let later = coach(reading)
        #expect(try await later.text(write("this is my test", seed: 5)) == "this is my test")
        #expect(later.profile.scores.count == 1)
    }

    @Test func wordsRunTogetherAreAskedForAgain() async {
        let reading = Reading()
        let session = GymSession(coach: coach(reading))
        session.begin(["two words"])
        reading.text = "twowords"
        session.strokes = Array(write("a").prefix(1))
        await session.keepCopy()
        #expect(session.phrase == "two words")
        #expect(session.note?.contains("space") == true)
        #expect(session.coach.profile.samples.isEmpty)
    }

    @Test func aSkippedPhraseTeachesNothing() async {
        let session = GymSession(coach: coach(Reading()))
        session.begin(["one", "two"])
        await session.skip()
        #expect(session.phrase == "two")
        await session.skip()
        #expect(session.step == .writing)
        #expect(session.coach.profile.samples.isEmpty)
    }

    @Test func aLineClearedByTheWriterIsNotLearned() async {
        let reading = Reading()
        let session = GymSession(coach: coach(reading))
        session.writeFreely()
        reading.text = "scribble"
        session.strokes = write("x")
        await session.mark()
        session.lines[0].words[0] = ReadWord(text: "")
        await session.save()
        #expect(session.coach.profile.samples.isEmpty && session.coach.profile.scores.isEmpty)
    }

    @Test func closingBeforeTheSamplesAreReadKeepsThem() async {
        let reading = Reading()
        await practise(GymSession(coach: coach(reading)), reading)
        let hurried = coach(reading)
        await hurried.finish()
        #expect(!hurried.profile.samples.isEmpty)
        let later = coach(reading)
        await later.load()
        #expect(!later.profile.samples.isEmpty)
    }

    @Test func damagedSamplesAreNeitherUsedNorWrittenOver() async throws {
        let damaged = Data("not json".utf8)
        try damaged.write(to: file)
        let reading = Reading()
        reading.text = "hello"
        let coach = coach(reading)
        #expect(try await coach.text(write("hello")) == "hello")
        #expect(coach.problem != nil)
        await coach.finish()
        #expect(try Data(contentsOf: file) == damaged)
        await coach.forgetEverything()
        #expect(coach.problem == nil)
        #expect(!FileManager.default.fileExists(atPath: file.path))
    }

    @Test func handwritingSearchIsReadAgainAfterPractice() async throws {
        let model = try AppModel(root: root)
        let reading = Reading()
        model.writing.recognize = { strokes, _ in [WrittenLine(strokes: strokes, guesses: [reading.text])] }
        let ink = write("this is my test", seed: 4)
        reading.text = "this is my tent"
        #expect(await model.inkText.read(ink) == "this is my tent")
        await practise(GymSession(coach: model.writing), reading)
        reading.text = "this is my tent"
        #expect(await model.inkText.read(ink) == "this is my test")
    }
}
