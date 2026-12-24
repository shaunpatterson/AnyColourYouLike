import Foundation

/// The words of a PDF page and where they are, in unit coordinates of the page from its top left.
public struct PageText: Equatable, Sendable {
    public struct Word: Equatable, Sendable {
        public let text: String
        public let box: Rect
        /// Whether it goes on from the word before without a space, as in Chinese.
        public let isJoined: Bool

        public init(_ text: String, box: Rect, isJoined: Bool = false) {
            (self.text, self.box, self.isJoined) = (text, box, isJoined)
        }

        /// Whether it stands beside the word before on the same line.
        func isLevel(with last: Rect) -> Bool {
            let shared = min(box.maxY, last.maxY) - max(box.minY, last.minY)
            return shared > min(box.height, last.height) / 2 && box.minX >= last.minX
        }
    }

    /// In the order they are read.
    public let words: [Word]

    public init(_ words: [Word]) { self.words = words }

    /// The word nearest to a place on the page, sooner along the line than above or below it.
    /// `aspect` is how far a step across goes compared with one down.
    func nearest(to p: Point, aspect: Double, where isShown: (Word) -> Bool) -> Int? {
        let linePull = 20.0
        func distance(_ box: Rect) -> Double {
            let across = max(0, box.minX - p.x, p.x - box.maxX) * aspect
            let down = max(0, box.minY - p.y, p.y - box.maxY)
            return hypot(across, down * linePull)
        }
        return words.indices.filter { isShown(words[$0]) }.map { ($0, distance(words[$0].box)) }
            .min { $0.1 < $1.1 }?.0
    }

    /// The words from one to another that can be seen. An ellipsis stands for those in between that cannot.
    func passage(_ range: ClosedRange<Int>, where isShown: (Word) -> Bool) -> Passage? {
        guard !words.isEmpty else { return nil }
        var (text, lines) = ("", [Rect]())
        var (hasGap, last) = (false, Word?.none)
        for word in words[range.clamped(to: 0...words.count - 1)] {
            guard isShown(word) else {
                hasGap = true
                continue
            }
            if hasGap, last != nil { text += " …" }
            if let last {
                let isLevel = !hasGap && word.isLevel(with: last.box)
                let isOneWord = !hasGap && (word.isJoined || !isLevel && Self.isBroken(last.text, before: word.text))
                if !isOneWord { text += " " }
                if isLevel {
                    lines[lines.count - 1] = lines[lines.count - 1].union(word.box)
                } else {
                    lines.append(word.box)
                }
            } else {
                lines.append(word.box)
            }
            text += word.text
            (hasGap, last) = (false, word)
        }
        return lines.isEmpty ? nil : Passage(text: text, lines: lines)
    }

    /// Whether a word was broken at the end of a line. The hyphen stays: it may belong there.
    private static func isBroken(_ start: String, before end: String) -> Bool {
        let isInWord = { (c: Character?) in c.map { $0.isLetter || $0.isNumber } ?? false }
        return start.last.map { "-‐".contains($0) } == true && isInWord(start.dropLast().last) && isInWord(end.first)
    }
}

/// Words picked from a page.
public struct Passage: Equatable, Sendable {
    public let text: String
    /// A box around the words of each line, in unit coordinates of the page.
    let lines: [Rect]
}
