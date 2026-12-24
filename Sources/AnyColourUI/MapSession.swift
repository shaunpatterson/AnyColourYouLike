import AnyColourCore
import Foundation
import Observation

/// The text of a knowledge map while somebody types it.
@MainActor
@Observable
final class MapSession {
    /// Something that is hard to type on glass, and that a button types instead.
    enum Mark: String, CaseIterable, Identifiable {
        case arrow = " -> "
        case dashed = " -- "
        case thick = " => "
        case kind = "Main: "

        var id: String { rawValue }

        var name: String {
            switch self {
            case .arrow: "Arrow"
            case .dashed: "Dashed Line"
            case .thick: "Thick Arrow"
            case .kind: "Main Node"
            }
        }

        var icon: String {
            switch self {
            case .arrow: "arrow.right"
            case .dashed: "ellipsis"
            case .thick: "arrowshape.right.fill"
            case .kind: "largecircle.fill.circle"
            }
        }
    }

    static let example = """
        Main: Garden
        Garden -grows-> Tomatoes, Beans
        Bees -visit-> Tomatoes, Beans
        """

    let request: MapRequest
    var text: String { didSet { if text != oldValue { read = KnowledgeText(text) } } }
    /// `nil` leaves the look of what is there as it is.
    var theme: MapTheme?
    var biggerHubs = false
    private(set) var read: KnowledgeText

    init(_ request: MapRequest) {
        self.request = request
        text = request.draft.text.written
        read = KnowledgeText(request.draft.text.written)
        theme = request.draft.isNew ? .earth : request.draft.map.theme
    }

    var isNew: Bool { request.draft.isNew }

    /// Whether all of it makes sense.
    var isReady: Bool { !read.isEmpty && read.problems.isEmpty }

    /// The map as it will be, without the lines that make no sense yet.
    var result: KnowledgeMap { request.draft.result(read, theme: theme, biggerHubs: biggerHubs) }

    /// The first two things that are wrong: more would push the text out of sight.
    var problems: [String] { read.problems.prefix(2).map { "Line \($0.line): \($0.message)" } }

    var summary: String {
        if read.isEmpty { return "Each line is a fact. The map appears here." }
        func count(_ n: Int, _ word: String) -> String { "\(n) \(word)\(n == 1 ? "" : "s")" }
        return "\(count(read.nodes.count, "node")) and \(count(read.facts.count, "line"))"
    }

    /// Types a mark where the cursor is, or at the end, and says where the cursor goes.
    func insert(_ mark: Mark, at place: Range<String.Index>?) -> String.Index {
        var range = place ?? text.endIndex..<text.endIndex
        var words = mark.rawValue
        if mark == .kind {
            // A line of its own.
            let start =
                text[..<range.lowerBound].lastIndex(where: \.isNewline).map { text.index(after: $0) } ?? text.startIndex
            range = start..<start
        } else if range.lowerBound > text.startIndex, text[text.index(before: range.lowerBound)] == " " {
            words = String(words.dropFirst())
        }
        let offset = text.distance(from: text.startIndex, to: range.lowerBound) + words.count
        text.replaceSubrange(range, with: words)
        return text.index(text.startIndex, offsetBy: offset)
    }
}
