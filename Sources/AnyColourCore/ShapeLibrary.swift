import Foundation

/// The built-in catalogue of ready-made vector shapes, searchable by name and category.
public enum ShapeLibrary {
    public struct Entry: Sendable, Identifiable, Equatable {
        /// Stable across launches, built from the category and name.
        public let id: String
        public let name: String
        public let category: String
        /// Closed outlines in unit coordinates of the frame (0...1, y down), filled with the non-zero rule.
        public let path: [PathElement]
    }

    /// Category names in the order they should be shown.
    public static let categories: [String] = sections.map(\.category)

    /// Every shape, grouped in `categories` order.
    public static let entries: [Entry] = sections.flatMap { category, drawings in
        drawings.map { drawing in
            Entry(id: slug(category, drawing.name), name: drawing.name, category: category, path: drawing.path)
        }
    }

    /// Shapes whose name or category contains every word of `query`, ignoring case and accents.
    /// An empty query returns everything.
    public static func search(_ query: String) -> [Entry] {
        let words = query.split(whereSeparator: \.isWhitespace)
        guard !words.isEmpty else { return entries }
        return entries.filter { entry in
            let text = "\(entry.name) \(entry.category)"
            return words.allSatisfy { text.localizedStandardContains($0) }
        }
    }

    /// A new board shape drawing `entry` inside `frame`.
    public static func shape(_ entry: Entry, frame: Rect) -> Shape {
        Shape(kind: .custom, frame: frame, path: entry.path)
    }

    private static var sections: [(category: String, drawings: [ShapeDrawing])] {
        [
            ("Basic", basicShapes),
            ("Arrows", arrowShapes),
            ("Flowchart", flowchartShapes),
            ("Callouts", calloutShapes),
            ("Stars and Banners", starShapes + bannerShapes),
            ("Math", mathShapes),
            ("Objects", everydayShapes + toolShapes + vehicleShapes),
            ("Symbols", symbolShapes + mediaShapes),
            ("Nature", natureShapes + wildlifeShapes),
            ("Places", placeShapes),
        ]
    }

    private static func slug(_ category: String, _ name: String) -> String {
        [category, name]
            .map { $0.lowercased().split { !$0.isLetter && !$0.isNumber }.joined(separator: "-") }
            .joined(separator: ".")
    }
}

/// One catalogue item before it is filed under a category.
struct ShapeDrawing: Sendable {
    let name: String
    let path: [PathElement]

    init(_ name: String, path: [PathElement]) {
        (self.name, self.path) = (name, path)
    }

    /// Draws from a script on a 100 x 100 grid; see `ShapeOutline.init(script:)`.
    init(_ name: String, _ script: String) {
        self.init(name, path: ShapeOutline(script: script).path)
    }
}
