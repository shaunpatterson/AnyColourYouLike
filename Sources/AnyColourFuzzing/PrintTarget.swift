import AnyColourCanvas
import AnyColourCore
import CoreGraphics
import Foundation

/// Boards on sheets of paper, and pages on boards.
@MainActor
enum PrintTarget {
    static func print(_ choices: Choices, _ folder: URL) async throws {
        try sheets(choices)
        try arrangement(choices)
        try pages(choices)
        if choices.once(in: 10) { try await file(choices, folder) }
    }

    private static func layout(_ choices: Choices, _ scales: [Double]) -> PrintLayout {
        PrintLayout(
            paper: choices.pick(PaperSize.printable),
            way: choices.below(3) == 0 ? .fitted : .poster(scale: choices.pick(scales)))
    }

    // MARK: Sheets

    private static let odd = [0, -1, 1e-9, 1e-3, 1e5, 1e8, 1e12, -1e9, .infinity, .nan]

    private static func sheets(_ choices: Choices) throws {
        let layout = layout(choices, [1, 0.01, 0.37, 2.5, 100, 0, -1, 1e9])
        let areas =
            [choices.rect()]
            + choices.several(upTo: 4) { _ in
                var area = choices.rect()
                if choices.once(in: 6) { area.width = choices.pick(odd) }
                if choices.once(in: 6) { area.x = choices.pick(odd) }
                // The very shape of a page, or nearly.
                if choices.once(in: 6) { area = layout.paper.rect(sideways: choices.once(in: 2)) }
                return area
            }
        choices.note("\(layout) \(areas)")
        guard let sheets = layout.sheets(for: areas) else {
            let isPlain = areas.allSatisfy { $0.width > 0 && $0.height > 0 && $0.width < 1e4 && abs($0.x) < 1e4 }
            try require(!isPlain || layout.way != .fitted, "nothing can be printed of \(areas)")
            return
        }
        try require(sheets.count <= PrintLayout.sheetLimit, "\(sheets.count) sheets")
        var rest = sheets[...]
        for area in areas {
            let count = rest.first?.part.map { $0.rows * $0.columns } ?? 1
            try require(rest.count >= count, "a sheet is missing")
            try covers(Array(rest.prefix(count)), area)
            rest = rest.dropFirst(count)
        }
        try require(rest.isEmpty, "there are \(rest.count) sheets too many")
    }

    /// Whether these sheets show all of the area and nothing else, and on the paper.
    private static func covers(_ sheets: [PrintSheet], _ area: Rect) throws {
        let slack = 1e-6 * (abs(area.x) + abs(area.y) + area.width + area.height)
        for (i, sheet) in sheets.enumerated() {
            let (place, part) = (sheet.place, sheet.area)
            let isOnPaper = sheet.size.insetBy(-1e-6).encloses(place) && place.width > 0 && place.height > 0
            try require(isOnPaper, "something is printed beside the paper: \(place) on \(sheet.size)")
            let isTrue =
                abs(place.width - part.width * sheet.scale) < 1e-6 * place.width + slack * sheet.scale
                && abs(place.height - part.height * sheet.scale) < 1e-6 * place.height + slack * sheet.scale
            try require(isTrue, "a sheet is stretched: \(part) as \(place) at \(sheet.scale)")
            try require(area.insetBy(-slack).encloses(part), "a sheet shows what is not to be printed")
            guard let spot = sheet.part else { continue }
            try require(i == spot.row * spot.columns + spot.column, "the sheets are out of order")
            if spot.column > 0 {
                try require(part.minX < sheets[i - 1].area.maxX, "there is a gap between two sheets across")
            }
            if spot.row > 0 {
                try require(part.minY < sheets[i - spot.columns].area.maxY, "there is a gap between two sheets down")
            }
        }
        guard let first = sheets.first, let last = sheets.last else { return }
        let whole = first.area.union(last.area)
        try require(whole.insetBy(slack).encloses(area.insetBy(2 * slack)), "the edge of \(area) is not printed")
        try require(Set(sheets.compactMap(\.part?.label)).count == sheets.count || sheets.count == 1, "two labels")
    }

    // MARK: Pages of a PDF

    private static func arrangement(_ choices: Choices) throws {
        let sizes = [choices.rect()] + choices.several(upTo: 20) { _ in choices.rect() }
        let width: Double = choices.pick([400, 1, 5_000])
        let frames = choices.pick(PageArrangement.self).frames(for: sizes, width: width, around: choices.point())
        try require(frames.count == sizes.count, "\(frames.count) of \(sizes.count) pages were placed")
        for (i, (frame, size)) in zip(frames, sizes).enumerated() {
            try require(frame.width <= width + 1e-6, "a page is \(frame.width) wide")
            let (shape, wanted) = (frame.width / frame.height, size.width / size.height)
            let isInShape = abs(shape / wanted - 1) < 1e-6
            try require(isInShape, "a page is stretched: \(size) as \(frame)")
            try require(!frames[(i + 1)...].contains { $0.intersects(frame) }, "two pages lie on each other")
        }
    }

    // MARK: Pages on a board

    private static func pages(_ choices: Choices) throws {
        let editor = Editor(board: choices.board(atMost: 5))
        let rulings: [Ruling?] = [nil, .lined, .grid, .cornell, Ruling(rawValue: "of a newer version")]
        let (paper, sideways) = (choices.pick(PaperSize.pages), choices.once(in: 2))
        let id = editor.addPage(paper, sideways: sideways, ruling: choices.pick(rulings), at: choices.point())
        try isPage(editor.item(id), paper, sideways)
        try choices.several(upTo: 5) { _ in
            switch choices.below(4) {
            case 0:
                let (other, turned) = (choices.pick(PaperSize.pages), choices.once(in: 2))
                editor.selection = [id]
                editor.setPage(other, sideways: turned)
                // It may have been deleted, locked, or made a plain box.
                guard let item = editor.item(id), item.isContainer, editor.board.isEditable(item) else { return }
                try isPage(item, other, turned)
            case 1: editor.turnPages()
            case 2: editor.setRuling(choices.pick(rulings))
            default: EditingSteps.take(on: editor, choices)
            }
            try Checks.canBeRead(editor.board, "with a page")
        }
        for item in editor.board.items {
            guard let ruling = Page(item)?.ruling else { continue }
            let isInside = ruling.lines(in: item.frame).allSatisfy { line in
                [line.from, line.to].allSatisfy(item.frame.insetBy(-1e-6).contains)
            }
            try require(isInside, "a page is ruled beyond its edge")
        }
    }

    private static func isPage(_ item: Item?, _ paper: PaperSize, _ sideways: Bool) throws {
        guard let item, let page = Page(item) else { throw Broken("a page is no page") }
        try require(page.paper == paper && page.isSideways == sideways, "a page became \(page), not \(paper)")
    }

    // MARK: The file

    private static func file(_ choices: Choices, _ folder: URL) async throws {
        let board = choices.board(atMost: 6)
        guard let area = Exporter.contentRect(board) else { return }
        let areas = board.scenes.isEmpty ? [area] : board.scenes.map(\.rect)
        guard let sheets = layout(choices, [0.1, 0.3, 1]).sheets(for: areas), sheets.count <= 12 else { return }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let file = folder.appending(path: "print.pdf")
        _ = try await BoardExport(board, images: [:], covers: .covered).print(sheets, to: file) { _ in }
        guard let document = CGPDFDocument(file as CFURL) else { throw Broken("what is to be printed is no PDF") }
        try require(
            document.numberOfPages == sheets.count, "\(document.numberOfPages) pages for \(sheets.count) sheets")
        for (i, sheet) in sheets.enumerated() {
            let size = document.page(at: i + 1)?.getBoxRect(.mediaBox).size ?? .zero
            let isRight = abs(size.width - sheet.size.width) < 0.01 && abs(size.height - sheet.size.height) < 0.01
            try require(isRight, "a sheet of \(sheet.size) is \(size) in the file")
        }
    }
}
