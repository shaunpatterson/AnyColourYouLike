import Foundation

/// A text style kept under a name, to use on any board.
public struct NamedTextStyle: Codable, Equatable, Sendable, Identifiable {
    public var id: UUID
    public var name: String
    public var style: TextStyle

    public init(id: UUID = UUID(), name: String, style: TextStyle) {
        (self.id, self.name, self.style) = (id, name, style)
    }
}

/// The text styles on offer: a few that are always there, then the person's own.
public struct TextStyleBook: Codable, Equatable, Sendable {
    /// In reading order, largest first.
    public static let builtIn: [(name: String, style: TextStyle)] = [
        ("Title", TextStyle(size: 34, bold: true)),
        ("Heading", TextStyle(size: 24, bold: true)),
        ("Body", TextStyle()),
        ("Caption", TextStyle(size: 13, color: RGBA(r: 0.4, g: 0.4, b: 0.42))),
    ]

    public private(set) var saved: [NamedTextStyle] = []

    public init() {
        // Nothing is saved to begin with.
    }

    /// Keeps a style. Saving under a name already in use replaces that style, whatever its capitals.
    /// Returns `false` if there is no name.
    @discardableResult
    public mutating func save(_ style: TextStyle, as title: String) -> Bool {
        let name = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { return false }
        if let i = saved.firstIndex(where: { $0.name.caseInsensitiveCompare(name) == .orderedSame }) {
            (saved[i].name, saved[i].style) = (name, style)
        } else {
            saved.append(NamedTextStyle(name: name, style: style))
        }
        return true
    }

    public mutating func remove(_ id: UUID) { saved.removeAll { $0.id == id } }

    /// What a style is called here. The person's own names win over the built-in ones.
    public func name(of style: TextStyle) -> String? {
        saved.first { $0.style == style }?.name ?? Self.builtIn.first { $0.style == style }?.name
    }
}
