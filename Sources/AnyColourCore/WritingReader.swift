import Foundation

/// A word as read, with other things it might say.
public struct ReadWord: Sendable, Equatable {
    public var text: String
    public var alternatives: [String]
    /// Whether the writer's own samples changed the recogniser's reading.
    public var personal: Bool

    public init(text: String, alternatives: [String] = [], personal: Bool = false) {
        (self.text, self.alternatives, self.personal) = (text, alternatives, personal)
    }
}

/// Corrects the recogniser's readings with what is known of one person's handwriting.
///
/// It first tries itself out on the samples, each time leaving out the one being read, and only steps in as far as
/// that made things better.
public struct WritingReader: Sendable {
    private struct Known: Sendable {
        var text, key, reading: String
        var shape: WordShape
    }

    /// How a sample would have been read without itself.
    private struct Trial {
        var plain, personal: Bool
        var distance: Double
    }

    private struct Match {
        var text: String
        var distance: Double
    }

    /// Below this many samples a good result could be luck.
    static let fewestSamples = 12
    /// Spoiling a right word is worse than leaving a wrong one.
    private static let spoilingCost = 3
    /// The nearest word must be this much nearer than the runner-up.
    private static let clearLead = 0.85
    private static let alternativeCount = 4

    private let known: [Known]
    /// The largest distance at which a sample overrules the recogniser; `nil` if that never helped.
    private let reach: Double?
    /// Share of the samples read rightly by the recogniser alone, and with the samples' help.
    public let plainShare, personalShare: Double

    public init(_ profile: WritingProfile) {
        let samples = profile.samples.compactMap { sample in
            WordShape(sample.strokes).map { shape in
                Known(
                    text: WritingProfile.bare(sample.text), key: WritingProfile.key(sample.text),
                    reading: WritingProfile.key(sample.reading), shape: shape)
            }
        }
        known = samples
        var trials: [Trial] = []
        for (index, sample) in samples.enumerated() {
            let match = Self.nearest(sample.shape, in: samples, except: index).first
            trials.append(
                Trial(
                    plain: sample.reading == sample.key, personal: match?.text.lowercased() == sample.key,
                    distance: match?.distance ?? .infinity))
        }
        func gain(_ limit: Double) -> Int {
            trials.reduce(0) { sum, t in
                guard t.distance <= limit, t.plain != t.personal else { return sum }
                return sum + (t.personal ? 1 : -Self.spoilingCost)
            }
        }
        let best = trials.map(\.distance).filter(\.isFinite).sorted().max { gain($0) < gain($1) }
        let useful = samples.count >= Self.fewestSamples ? best.flatMap { gain($0) > 0 ? $0 : nil } : nil
        reach = useful
        let total = Double(max(1, trials.count))
        plainShare = Double(trials.count(where: \.plain)) / total
        personalShare = Double(trials.count { $0.distance <= useful ?? -1 ? $0.personal : $0.plain }) / total
    }

    /// Whether the samples have shown that they improve the reading.
    public var helps: Bool { reach != nil }

    public func read(_ line: WrittenLine) -> [ReadWord] {
        let guesses = line.guesses.map(WritingProfile.words)
        guard let first = guesses.first else { return [] }
        let ink = WrittenLine.split(line.strokes, into: first.count)
        return first.enumerated().map { index, word in
            var others = guesses.dropFirst().filter { $0.count == first.count }.map { $0[index] }
            let matches = ink.flatMap { WordShape($0[index]) }.map { Self.nearest($0, in: known) } ?? []
            var result = ReadWord(text: word)
            if let reach, let match = matches.first, match.distance <= reach,
                match.text.lowercased() != WritingProfile.key(word)
            {
                result.text = Self.keepingPunctuation(of: word, around: match.text)
                result.personal = true
                others.insert(word, at: 0)
            }
            others += matches.map(\.text)
            for other in others where result.alternatives.count < Self.alternativeCount {
                let taken = ([result.text] + result.alternatives).map(WritingProfile.key)
                if !taken.contains(WritingProfile.key(other)) { result.alternatives.append(other) }
            }
            return result
        }
    }

    public func text(_ line: WrittenLine) -> String { read(line).map(\.text).joined(separator: " ") }

    /// The words whose samples look most like this, nearest first; none if the first is no clear winner.
    private static func nearest(_ shape: WordShape, in known: [Known], except skipped: Int? = nil) -> [Match] {
        var best: [String: Match] = [:]
        for (index, sample) in known.enumerated() where index != skipped {
            let distance = sample.shape.distance(to: shape)
            if distance < best[sample.key]?.distance ?? .infinity {
                best[sample.key] = Match(text: sample.text, distance: distance)
            }
        }
        let ranked = best.values.sorted { ($0.distance, $0.text) < ($1.distance, $1.text) }
        if ranked.count > 1, ranked[0].distance > ranked[1].distance * clearLead { return [] }
        return Array(ranked.prefix(2))
    }

    private static func keepingPunctuation(of word: String, around text: String) -> String {
        let bare = WritingProfile.bare(word)
        guard !bare.isEmpty, let range = word.range(of: bare) else { return text }
        return word.replacingCharacters(in: range, with: text)
    }
}
