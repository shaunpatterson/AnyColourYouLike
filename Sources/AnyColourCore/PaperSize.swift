import Foundation

/// A sheet of paper, or a screen. A board unit is a point, 72 to the inch, so a page on the board has its real size.
public struct PaperSize: Hashable, Identifiable, Sendable {
    public let name: String
    /// Upright, in points.
    public let width: Double
    public let height: Double

    public var id: String { name }

    private init(_ name: String, _ width: Double, _ height: Double) {
        (self.name, self.width, self.height) = (name, width, height)
    }

    private init(_ name: String, millimeters width: Double, _ height: Double) {
        self.init(name, width * 72 / 25.4, height * 72 / 25.4)
    }

    public static let a4 = Self("A4", millimeters: 210, 297)
    public static let a3 = Self("A3", millimeters: 297, 420)
    public static let letter = Self("Letter", 612, 792)
    public static let legal = Self("Legal", 612, 1_008)
    public static let tabloid = Self("Tabloid", 792, 1_224)
    /// As large as a slide in Keynote and PowerPoint.
    public static let slide = Self("16:9", 540, 960)

    /// What a printer takes.
    public static let printable = [a4, a3, letter, legal, tabloid]
    /// What a page on the board can be.
    public static let pages = [a4, a3, letter, slide]

    /// What most printers hold in a country: Letter in and near the United States, A4 everywhere else.
    public static func usual(in region: Locale.Region?) -> Self {
        let american: Set<Locale.Region> = [
            .unitedStates, .canada, .mexico, .philippines, .chile, .colombia, .venezuela, .costaRica, .guatemala,
            .panama, .puertoRico, .elSalvador, .nicaragua, .dominicanRepublic,
        ]
        return region.map(american.contains) == true ? .letter : .a4
    }

    /// The page, on its side or upright.
    public func rect(sideways: Bool) -> Rect {
        Rect(x: 0, y: 0, width: sideways ? height : width, height: sideways ? width : height)
    }

    /// Whether a frame has this size, and which way up. `nil` when it has another.
    public func orientation(of frame: Rect) -> Bool? {
        [false, true].first { sideways in
            let page = rect(sideways: sideways)
            return abs(page.width - frame.width) < 0.5 && abs(page.height - frame.height) < 0.5
        }
    }
}
