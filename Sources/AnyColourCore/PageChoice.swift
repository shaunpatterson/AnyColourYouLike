import Foundation

/// Which pages of a PDF go on a board.
public enum PageChoice: Equatable, Sendable {
    case all
    /// Page numbers and ranges, such as `1-3, 7`.
    case some(String)
    case one(Int)

    /// The most pages placed at once.
    public static let limit = 200

    /// The page numbers in order, each once. `nil` when they cannot be read, do not exist or are too many.
    public func pages(of count: Int) -> [Int]? {
        switch self {
        case .all: count > 0 && count <= Self.limit ? Array(1...count) : nil
        case .one(let page): page >= 1 && page <= count ? [page] : nil
        case .some(let text): Self.pages(in: text, of: count)
        }
    }

    private static func pages(in text: String, of count: Int) -> [Int]? {
        var chosen: Set<Int> = []
        for part in text.split(whereSeparator: { ",;".contains($0) || $0.isNewline }) {
            let ends = part.split(omittingEmptySubsequences: false) { "-–—".contains($0) }
                .map { Int($0.trimmingCharacters(in: .whitespaces)) }
            guard let first = ends[0], let last = ends[ends.count - 1], ends.count <= 2,
                first >= 1, first <= last, last <= count, last - first < limit
            else { return nil }
            chosen.formUnion(first...last)
            if chosen.count > limit { return nil }
        }
        return chosen.isEmpty ? nil : chosen.sorted()
    }
}

/// How several pages are laid out.
public enum PageArrangement: String, Sendable, CaseIterable {
    case column, grid

    static let gap = 24.0

    /// Where pages of these sizes go, with the first centred on `centre` and the rest below and to the right of it.
    /// They keep their sizes relative to each other; the widest is `width` wide.
    public func frames(for sizes: [Rect], width: Double, around centre: Point) -> [Rect] {
        guard let first = sizes.first, let widest = sizes.map(\.width).max(), widest > 0 else { return [] }
        let scale = width / widest
        let columns = self == .column ? 1 : Int(Double(sizes.count).squareRoot().rounded(.up))
        var frames: [Rect] = []
        var top = centre.y - first.height * scale / 2
        for start in stride(from: 0, to: sizes.count, by: columns) {
            let row = sizes[start..<min(start + columns, sizes.count)]
            for (column, size) in row.enumerated() {
                let middle = centre.x + Double(column) * (width + Self.gap)
                frames.append(
                    Rect(
                        x: middle - size.width * scale / 2, y: top, width: size.width * scale,
                        height: size.height * scale))
            }
            top += (row.map(\.height).max() ?? 0) * scale + Self.gap
        }
        return frames
    }
}
