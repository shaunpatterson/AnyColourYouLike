import AnyColourCore
import Foundation
import Observation

/// One visit to the handwriting gym: copy out some phrases, write something freely, then mark the reading of it.
@MainActor
@Observable
final class GymSession {
    enum Step: Equatable { case start, copying(Int), writing, marking, finished }

    /// A line of free writing being marked.
    struct Line: Identifiable {
        let id = UUID()
        let ink: WrittenLine
        /// What was made of it, before any corrections.
        let read: [String]
        var words: [ReadWord]

        var text: String {
            get { words.map(\.text).filter { !$0.isEmpty }.joined(separator: " ") }
            set {
                words = newValue.split(whereSeparator: \.isWhitespace).map {
                    ReadWord(text: String($0))
                }
            }
        }
    }

    private(set) var step = Step.start
    private(set) var phrases: [String] = []
    /// What to tell the writer about the last thing they wrote.
    private(set) var note: String?
    private(set) var busy = false
    private(set) var score: WritingScore?
    var strokes: [Stroke] = []
    var lines: [Line] = []

    let coach: WritingCoach

    init(coach: WritingCoach) { self.coach = coach }

    var phrase: String? {
        if case .copying(let index) = step { phrases[index] } else { nil }
    }

    func begin(rounds: Int) {
        var random = SystemRandomNumberGenerator()
        begin(WritingPrompts.pick(rounds, weak: coach.profile.weakLetters, using: &random))
    }

    func begin(_ phrases: [String]) {
        self.phrases = phrases
        go(to: phrases.isEmpty ? .writing : .copying(0))
    }

    /// Learns the phrase just copied and shows the next one.
    func keepCopy() async {
        guard let phrase, !strokes.isEmpty, !busy else { return }
        busy = true
        defer { busy = false }
        let ink = strokes
        guard let read = try? await coach.lines(ink) else {
            note = "That could not be read just now. Try again."
            return
        }
        // The box holds one phrase, so writing that wandered onto two lines is still one line.
        let count = read.map(\.guesses.count).max() ?? 0
        let guesses = (0..<count).map { n in
            read.compactMap { $0.guesses.indices.contains(n) ? $0.guesses[n] : $0.guesses.first }.joined(separator: " ")
        }
        guard coach.learn(WrittenLine(strokes: ink, guesses: guesses), says: phrase) else {
            note = "Leave a clear space between the words, on one line, and try again."
            return
        }
        await next()
        let plain = guesses.first ?? ""
        note =
            plain.lowercased() == phrase
            ? "Read it right." : plain.isEmpty ? "Learned that." : "Read as “\(plain)”. Learned."
    }

    func skip() async { await next() }

    private func next() async {
        guard case .copying(let index) = step else { return }
        if index + 1 < phrases.count {
            go(to: .copying(index + 1))
        } else {
            await coach.finish()
            go(to: .writing)
        }
    }

    func writeFreely() { go(to: .writing) }

    /// Reads the free writing, for the writer to mark.
    func mark() async {
        guard !strokes.isEmpty, !busy else { return }
        busy = true
        defer { busy = false }
        guard let read = try? await coach.lines(strokes), !read.isEmpty else {
            note = "No words were found. Write a little larger and try again."
            return
        }
        let reader = coach.reader
        lines = read.map { line in
            let words = reader.read(line)
            return Line(ink: line, read: words.map(\.text), words: words)
        }
        step = .marking
        note = nil
    }

    /// Learns from the marked reading.
    func save() async {
        guard step == .marking, !busy else { return }
        busy = true
        defer { busy = false }
        var (words, right) = (0, 0)
        for line in lines {
            let actual = line.words.flatMap { $0.text.split(whereSeparator: \.isWhitespace).map(String.init) }
            // A line cleared by the writer was not writing at all.
            guard !actual.isEmpty else { continue }
            let marked = WritingScore(date: .now, read: line.read, actual: actual)
            (words, right) = (words + marked.words, right + marked.right)
            _ = coach.learn(line.ink, says: actual.joined(separator: " "))
        }
        let total = WritingScore(date: .now, words: words, right: right)
        if words > 0 { coach.record(total) }
        await coach.finish()
        score = total
        step = .finished
    }

    private func go(to next: Step) { (step, strokes, note) = (next, [], nil) }
}
