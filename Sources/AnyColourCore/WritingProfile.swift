import Foundation

/// A word someone wrote, with what it says.
public struct WritingSample: Codable, Sendable, Identifiable {
    public var id: UUID
    public var text: String
    /// What the recogniser made of it on its own.
    public var reading: String
    public var strokes: [Stroke]

    public init(id: UUID = UUID(), text: String, reading: String, strokes: [Stroke]) {
        (self.id, self.text, self.reading, self.strokes) = (id, text, reading, strokes)
    }
}

/// How one graded piece of free writing went.
public struct WritingScore: Codable, Sendable, Equatable {
    public var date: Date
    public var words: Int
    public var right: Int

    public init(date: Date, words: Int, right: Int) { (self.date, self.words, self.right) = (date, words, right) }

    /// Marks a reading against what was really written.
    public init(date: Date, read: [String], actual: [String]) {
        let pairs = zip(actual, LetterMatch.pair(actual, with: read))
        self.init(
            date: date, words: actual.count,
            right: pairs.count { word, got in got.map(WritingProfile.key) == WritingProfile.key(word) })
    }

    public var share: Double { words == 0 ? 0 : Double(right) / Double(words) }
}

/// One person's handwriting: samples of words they wrote, and how well they have been read.
public struct WritingProfile: Codable, Sendable {
    /// Newer samples push out older ones, so the profile follows a changing hand and stays quick to search.
    static let sampleLimit = 400
    static let perWordLimit = 6
    /// Anything longer than this is not a word, and says nothing about how letters are written.
    private static let longestWord = 100

    public private(set) var samples: [WritingSample] = []
    public private(set) var scores: [WritingScore] = []

    public init() {}

    public init(contentsOf url: URL) throws {
        self = try JSONDecoder().decode(Self.self, from: Data(contentsOf: url))
    }

    /// Replaces the file in one step, so a crash leaves the old samples or the new ones.
    public func save(to url: URL) throws {
        try DurableFile.replace(url, with: JSONEncoder().encode(self), flush: F_FULLFSYNC)
    }

    /// Learns a line that says `text`. Returns how many words could be told apart and kept.
    @discardableResult
    public mutating func learn(_ line: WrittenLine, says text: String) -> Int {
        let words = Self.words(text)
        guard let ink = WrittenLine.split(line.strokes, into: words.count) else { return 0 }
        let read = Self.words(line.guesses.first ?? "")
        let readings = LetterMatch.pair(words, with: read)
        for (index, word) in words.enumerated() where !Self.key(word).isEmpty {
            samples.append(WritingSample(text: word, reading: readings[index] ?? "", strokes: ink[index]))
            let same = samples.indices.filter { Self.key(samples[$0].text) == Self.key(word) }
            if same.count > Self.perWordLimit { samples.remove(at: same[0]) }
        }
        if samples.count > Self.sampleLimit { samples.removeFirst(samples.count - Self.sampleLimit) }
        return words.count
    }

    public mutating func record(_ score: WritingScore) { scores.append(score) }

    /// Every word learnt, for telling the recogniser what to expect.
    public var vocabulary: [String] { Set(samples.map { Self.bare($0.text) }).sorted() }

    /// Letters that are often misread, worst first.
    public var weakLetters: [Character] {
        var seen: [Character: (total: Int, wrong: Int)] = [:]
        for sample in samples {
            // Lining up takes room for every letter of one with every letter of the other.
            let (text, reading) = (Self.key(sample.text), Self.key(sample.reading))
            guard max(text.count, reading.count) <= Self.longestWord else { continue }
            for (wanted, got) in LetterMatch.align(text, reading) {
                guard let wanted else { continue }
                seen[wanted, default: (0, 0)].total += 1
                if wanted != got { seen[wanted, default: (0, 0)].wrong += 1 }
            }
        }
        // One slip is an accident; twice is a habit.
        return seen.filter { $0.value.wrong > 1 }
            .sorted { a, b in
                let (x, y) = (
                    Double(a.value.wrong) / Double(a.value.total), Double(b.value.wrong) / Double(b.value.total)
                )
                return x == y ? a.key < b.key : x > y
            }
            .map(\.key)
    }

    static func words(_ text: String) -> [String] { text.split(whereSeparator: \.isWhitespace).map(String.init) }

    /// The word without punctuation around it.
    static func bare(_ word: String) -> String {
        guard let start = word.firstIndex(where: { $0.isLetter || $0.isNumber }),
            let end = word.lastIndex(where: { $0.isLetter || $0.isNumber })
        else { return "" }
        return String(word[start...end])
    }

    /// Two words with the same key count as the same word.
    static func key(_ word: String) -> String { bare(word).lowercased() }
}

/// Lines up two texts to see what was mistaken for what.
enum LetterMatch {
    /// Pairs of wanted and got, with `nil` where one side has nothing.
    static func align<S: Collection>(_ wanted: S, _ got: S) -> [(S.Element?, S.Element?)] where S.Element: Equatable {
        let (a, b) = (Array(wanted), Array(got))
        var cost = Array(repeating: Array(0...b.count), count: a.count + 1)
        for i in 0...a.count { cost[i][0] = i }
        for i in a.indices {
            for j in b.indices {
                cost[i + 1][j + 1] = min(
                    cost[i][j] + (a[i] == b[j] ? 0 : 1), cost[i][j + 1] + 1, cost[i + 1][j] + 1)
            }
        }
        var (i, j) = (a.count, b.count)
        var pairs: [(S.Element?, S.Element?)] = []
        while i > 0 || j > 0 {
            if i > 0, j > 0, cost[i][j] == cost[i - 1][j - 1] + (a[i - 1] == b[j - 1] ? 0 : 1) {
                (i, j) = (i - 1, j - 1)
                pairs.append((a[i], b[j]))
            } else if i > 0, cost[i][j] == cost[i - 1][j] + 1 {
                i -= 1
                pairs.append((a[i], nil))
            } else {
                j -= 1
                pairs.append((nil, b[j]))
            }
        }
        return pairs.reversed()
    }

    /// What was read for each word: by position when the counts agree, else the best line-up.
    static func pair(_ words: [String], with read: [String]) -> [String?] {
        if words.count == read.count { return read }
        let keys = align(words.map(WritingProfile.key), read.map(WritingProfile.key))
        return keys.filter { $0.0 != nil }.map(\.1)
    }
}
