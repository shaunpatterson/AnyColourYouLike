import AnyColourCanvas
import AnyColourCore
import Foundation
import Observation

/// What to print and how, while the person decides. It works on the board as it was when they began.
@MainActor
@Observable
final class PrintSession {
    enum Part: CaseIterable { case everything, selection }

    enum Way: CaseIterable {
        case sheet, frames, scenes, poster

        var title: String {
            switch self {
            case .sheet: "One Sheet"
            case .frames: "A Sheet for Each Frame"
            case .scenes: "A Sheet for Each Scene"
            case .poster: "Poster"
            }
        }
    }

    static let percents = 1.0...10_000.0

    var part: Part { didSet { if !ways.contains(way) { way = .sheet } } }
    var way: Way
    var paper: PaperSize
    /// How large a poster is, compared with the board at full size.
    var percent = 100.0
    @ObservationIgnored private let editor: Editor

    init(_ editor: Editor, paper: PaperSize) {
        (self.editor, self.paper) = (editor, paper)
        part = editor.selection.isEmpty ? .everything : .selection
        way = .sheet
        // Whoever made pages wants pages.
        if ways.contains(.frames) { way = .frames }
    }

    var canChoosePart: Bool { !editor.selection.isEmpty }

    /// Those that make sense for what is on the board.
    var ways: [Way] {
        Way.allCases.filter { way in
            switch way {
            case .sheet, .poster: true
            case .frames: !frames.isEmpty
            case .scenes: part == .everything && !editor.board.scenes.isEmpty
            }
        }
    }

    private var frames: [Item] {
        part == .selection ? editor.framesInHand : editor.board.visibleItems.filter(\.isContainer)
    }

    /// A frame in another one is on that one's sheet.
    private static func outermost(_ frames: [Item]) -> [Item] {
        let ids = Set(frames.map(\.id))
        return frames.filter { $0.meta.container.map(ids.contains) != true }
    }

    // MARK: What comes out

    /// The board as it is printed, and the areas of it that go on paper.
    var content: (board: Board, areas: [Rect]) {
        var board = editor.board
        if way == .frames {
            // In the order they are read, as a stack of paper is.
            let chosen = Editor.inReadingOrder(Self.outermost(frames))
            return (board.excerpt(of: chosen)?.board ?? board, chosen.map(\.frame))
        }
        if part == .selection { board.items = editor.selectedWithContents }
        if way == .scenes { return (board, board.scenes.map(\.rect)) }
        return (board, Exporter.contentRect(board).map { [$0] } ?? [])
    }

    var layout: PrintLayout {
        let scale = min(max(percent, Self.percents.lowerBound), Self.percents.upperBound) / 100
        return PrintLayout(paper: paper, way: way == .poster ? .poster(scale: scale) : .fitted)
    }

    /// `nil` when that is more paper than anyone means to use.
    var sheets: [PrintSheet]? { layout.sheets(for: content.areas) }

    /// What the person is about to get.
    var summary: String {
        let areas = content.areas
        guard !areas.isEmpty else { return "There is nothing to print." }
        guard let needed = layout.sheets(for: areas) else {
            return way == .poster || areas.count > PrintLayout.sheetLimit
                ? "That would take more than \(PrintLayout.sheetLimit) sheets."
                : "The items are too far apart to print."
        }
        let count = needed.count == 1 ? "1 sheet of \(paper.name)" : "\(needed.count) sheets of \(paper.name)"
        if way == .poster, let sheet = needed.first {
            let whole = Self.size(areas[0], times: sheet.scale)
            guard let spot = sheet.part else { return "\(count). The picture is \(whole)." }
            return "\(count), \(spot.columns) across and \(spot.rows) down. Put together, \(whole)."
        }
        guard needed.count == 1, let shown = needed.first?.scale else { return "\(count)." }
        return "\(count), at \(shown.formatted(.percent.precision(.significantDigits(1...3)))) of full size."
    }

    /// In the units people measure paper with where they are.
    private static func size(_ area: Rect, times scale: Double) -> String {
        let isMetric = Locale.current.measurementSystem != .us
        let unit = BoardScale(unit: isMetric ? .centimeters : .inches)
        return unit.text(area.width * scale, by: area.height * scale)
    }
}
