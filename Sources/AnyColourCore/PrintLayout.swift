import Foundation

/// How a board is laid out on sheets of paper.
public struct PrintLayout: Equatable, Sendable {
    public enum Way: Equatable, Sendable {
        /// Each area on a sheet of its own, as large as fits.
        case fitted
        /// One area across as many sheets as it takes. At 1 a board unit is a point, so lengths come out as they are.
        case poster(scale: Double)
    }

    /// Printers cannot print to the edge.
    static let margin = 24.0
    /// Shown on both sheets where two meet, to stick them together: a centimetre.
    static let overlap = 72 / 2.54
    /// More than anyone means to print, and as many as can be counted in a moment.
    public static let sheetLimit = 500
    public static let scales = 0.01...100.0

    public var paper: PaperSize
    public var way: Way

    public init(paper: PaperSize, way: Way) { (self.paper, self.way) = (paper, way) }

    /// The sheets for `areas` of the board, row by row. Each is turned whichever way takes less paper. `nil` when
    /// there would be more than `sheetLimit`, or an area makes no sense.
    public func sheets(for areas: [Rect]) -> [PrintSheet]? {
        var sheets: [PrintSheet] = []
        for area in areas {
            guard area.isUsable else { return nil }
            switch way {
            case .fitted: sheets.append(fitted(area))
            case .poster(let scale):
                guard let poster = poster(area, scale: min(max(scale, Self.scales.lowerBound), Self.scales.upperBound))
                else { return nil }
                sheets += poster
            }
            if sheets.count > Self.sheetLimit { return nil }
        }
        return sheets
    }

    private func fitted(_ area: Rect) -> PrintSheet {
        let sheets = [false, true].map { sideways in
            let page = paper.rect(sideways: sideways)
            // A page of the paper's own shape is the sheet: a margin around it would only shrink it.
            let isPage = abs(page.width / page.height / (area.width / area.height) - 1) < 0.005
            let room = isPage ? page : page.insetBy(Self.margin)
            let scale = min(room.width / area.width, room.height / area.height)
            let (width, height) = (area.width * scale, area.height * scale)
            let place = Rect(x: page.midX - width / 2, y: page.midY - height / 2, width: width, height: height)
            return PrintSheet(size: page, area: area, place: place, scale: scale)
        }
        return sheets[1].scale > sheets[0].scale ? sheets[1] : sheets[0]
    }

    private func poster(_ area: Rect, scale: Double) -> [PrintSheet]? {
        let choices = [false, true].map { sideways in
            let room = paper.rect(sideways: sideways).insetBy(Self.margin)
            return (
                sideways: sideways, room: room, across: Self.count(area.width * scale, room.width),
                down: Self.count(area.height * scale, room.height)
            )
        }
        let best = choices[1].across * choices[1].down < choices[0].across * choices[0].down ? choices[1] : choices[0]
        guard best.across * best.down <= Double(Self.sheetLimit) else { return nil }
        let (across, down) = (Int(best.across), Int(best.down))
        return (0..<down).flatMap { row in
            (0..<across).map { column in
                let x = area.x + Double(column) * (best.room.width - Self.overlap) / scale
                let y = area.y + Double(row) * (best.room.height - Self.overlap) / scale
                let part = Rect(
                    x: x, y: y, width: min(area.maxX - x, best.room.width / scale),
                    height: min(area.maxY - y, best.room.height / scale))
                return PrintSheet(
                    size: paper.rect(sideways: best.sideways), area: part,
                    place: Rect(
                        x: best.room.x, y: best.room.y, width: part.width * scale, height: part.height * scale),
                    scale: scale,
                    part: across * down == 1 ? nil : .init(row: row, column: column, rows: down, columns: across))
            }
        }
    }

    /// How many sheets with `room` it takes to cover `length`, when each shares a strip with the next.
    private static func count(_ length: Double, _ room: Double) -> Double {
        // An exact fit must not take another sheet because of rounding.
        max(1, ((length - overlap) / (room - overlap) - 1e-9).rounded(.up))
    }
}

/// One sheet of paper, with a part of the board on it.
public struct PrintSheet: Equatable, Sendable {
    /// Where a sheet goes in a poster, counted from the top left.
    public struct Part: Equatable, Sendable {
        public let row: Int
        public let column: Int
        public let rows: Int
        public let columns: Int

        /// "B3" is the third sheet of the second row.
        public var label: String {
            var (left, letters) = (row, "")
            repeat {
                letters = String(UnicodeScalar(UInt8(65 + left % 26))) + letters
                left = left / 26 - 1
            } while left >= 0
            return "\(letters)\(column + 1)"
        }
    }

    /// The sheet, in points.
    public let size: Rect
    /// The part of the board on it.
    public let area: Rect
    /// Where on the sheet that goes.
    public let place: Rect
    /// Points on paper for each board unit.
    public let scale: Double
    /// `nil` when the sheet stands alone.
    public var part: Part?
}

private extension Rect {
    var isUsable: Bool {
        [x, y, width, height].allSatisfy { abs($0) < 1e9 } && width > 0 && height > 0
    }
}
