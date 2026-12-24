import Foundation

public extension RichText {
    // MARK: Words

    /// Takes in a text that was changed in one place, working out where. `caret` is where the typing ended.
    mutating func setText(_ new: String, caret: Int? = nil, format: TextFormat? = nil) {
        // Not `==`, by which "é" is the same however it is made up, while its length is not.
        guard !new.utf16.elementsEqual(text.utf16) else { return }
        if runs.isEmpty, lines.isEmpty, format ?? TextFormat() == TextFormat() {
            text = new
            return
        }
        let (old, next) = (Array(text.utf16), Array(new.utf16))
        let shorter = min(old.count, next.count)
        func opening(_ limit: Int) -> Int { (0..<limit).first { old[$0] != next[$0] } ?? limit }
        func ending(_ limit: Int) -> Int {
            (0..<limit).first { old[old.count - 1 - $0] != next[next.count - 1 - $0] } ?? limit
        }
        let (head, tail): (Int, Int)
        if let caret {
            // In "aa" the new "a" could be any of three; the caret says which.
            tail = ending(min(shorter, next.count - min(max(caret, 0), next.count)))
            head = opening(shorter - tail)
        } else {
            head = opening(shorter)
            tail = ending(shorter - head)
        }
        let range = head..<(old.count - tail)
        // A word typed over others looks like the first of them; a rewrite only if they all looked the same.
        let kept = format ?? (caret == nil && !range.isEmpty ? common(in: range) : nil)
        splice(
            range, with: String(decoding: next[head..<(next.count - tail)], as: UTF16.self), format: kept, giving: new)
    }

    private func common(in range: Range<Int>) -> TextFormat {
        let first = format(at: range.lowerBound)
        return spans.filter { $0.range.overlaps(range) }.allSatisfy { $0.format == first } ? first : TextFormat()
    }

    /// `new` replaces `range`, after which the whole text is `result`.
    private mutating func splice(_ range: Range<Int>, with new: String, format: TextFormat?, giving result: String) {
        let start = range.lowerBound
        let look = format ?? (range.isEmpty ? inherited(at: start) : self.format(at: start))
        spliceLines(range, with: new)
        let count = new.utf16.count
        var next = [TextRun(start: start, length: count, format: look)]
        for run in runs {
            let end = run.start + run.length
            next.append(
                TextRun(start: run.start, length: min(end, start) - run.start, format: run.format))
            let rest = max(run.start, range.upperBound)
            next.append(TextRun(start: rest + count - range.count, length: end - rest, format: run.format))
        }
        (text, runs) = (result, next.filter { $0.length > 0 })
        settle()
    }

    // MARK: Looks

    /// Changes the style of part of the text. All of it, or a text still empty, is the same as the whole item,
    /// but for how the item is aligned.
    mutating func restyle(_ range: Range<Int>, _ body: (inout TextStyle) -> Void) {
        let whole = aligned(range)
        if whole.count == length {
            restyleAll { style in
                let (alignment, list) = (style.alignment, style.list)
                body(&style)
                (style.alignment, style.list) = (alignment, list)
            }
            return
        }
        let base = style
        reformat(whole) { format in
            var part = format.style(over: base)
            body(&part)
            format = TextFormat(part, over: base, link: format.link)
        }
    }

    /// Changes the style of the whole item. Parts that differ get the same change and keep their other differences:
    /// making everything bold leaves nothing that is not, and leaves a red word red.
    mutating func restyleAll(_ body: (inout TextStyle) -> Void) {
        let old = style
        body(&style)
        for i in runs.indices {
            var part = runs[i].format.style(over: old)
            body(&part)
            runs[i].format = TextFormat(part, over: style, link: runs[i].format.link)
        }
        settle()
    }

    /// Links part of the text to a web address, or takes its links away.
    mutating func setLink(_ link: String?, in range: Range<Int>) {
        reformat(aligned(range)) { $0.link = link }
    }

    private mutating func reformat(_ range: Range<Int>, _ body: (inout TextFormat) -> Void) {
        runs = spans.flatMap { span -> [TextRun] in
            let inside = range.clamped(to: span.range)
            var changed = span.format
            if !inside.isEmpty { body(&changed) }
            return [
                (span.range.lowerBound..<inside.lowerBound, span.format), (inside, changed),
                (inside.upperBound..<span.range.upperBound, span.format),
            ]
            .map { TextRun(start: $0.0.lowerBound, length: $0.0.count, format: $0.1) }
        }
        settle()
    }
}
