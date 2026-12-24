import AnyColourCore
import CoreGraphics
import Foundation
import PDFKit

extension PDFFile {
    /// The words of a page and where they are, for picking some of them. Empty for a scan, and for no such page.
    public func words(ofPage number: Int) -> PageText {
        guard let page = page(number), let size = size(ofPage: number), let all = page.string else {
            return PageText([])
        }
        let text = String(all.prefix(Self.wordLimit))
        let toRead = page.transform(for: .cropBox)
        let whole = CGRect(x: 0, y: 0, width: 1, height: 1)
        let words = Self.ranges(in: text).compactMap { range, isJoined -> PageText.Word? in
            guard let found = page.selection(for: NSRange(range, in: text)) else { return nil }
            let box = found.bounds(for: page).applying(toRead)
            let unit = CGRect(
                x: box.minX / size.width, y: 1 - box.maxY / size.height, width: box.width / size.width,
                height: box.height / size.height)
            // A file may hold words beside its pages, where nobody sees them.
            guard unit.width > 0, unit.height > 0, whole.contains(CGPoint(x: unit.midX, y: unit.midY)) else {
                return nil
            }
            return PageText.Word(
                String(text[range]), box: Rect(x: unit.minX, y: unit.minY, width: unit.width, height: unit.height),
                isJoined: isJoined)
        }
        return PageText(words)
    }

    /// Runs of letters between spaces. Languages written without spaces are parted by the system, which knows them.
    private static func ranges(in text: String) -> [(range: Range<String.Index>, isJoined: Bool)] {
        text.split(whereSeparator: \.isWhitespace).flatMap { run -> [(Range<String.Index>, Bool)] in
            guard run.unicodeScalars.contains(where: \.isUnspaced) else {
                return [(run.startIndex..<run.endIndex, false)]
            }
            var starts = [run.startIndex]
            // Punctuation stays with the word before it.
            text.enumerateSubstrings(in: run.startIndex..<run.endIndex, options: .byWords) { _, word, _, _ in
                if word.lowerBound > run.startIndex { starts.append(word.lowerBound) }
            }
            return zip(starts, starts.dropFirst() + [run.endIndex]).map { ($0..<$1, $0 != run.startIndex) }
        }
    }
}

private extension Unicode.Scalar {
    /// Whether it belongs to a script written without spaces: Thai, Lao, Burmese, Khmer, Chinese or Japanese.
    var isUnspaced: Bool {
        switch value {
        case 0x0E00...0x0EFF, 0x1000...0x109F, 0x1780...0x17FF, 0x2E80...0x9FFF, 0xF900...0xFAFF, 0x20000...0x3FFFF:
            true
        default: false
        }
    }
}
