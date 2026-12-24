import Foundation

/// The colors of a sequence diagram.
public enum SequenceTheme: String, Sendable, CaseIterable {
    /// Everybody has a color of their own, and so do their messages.
    case spectrum, ocean, meadow, plain

    public var name: String { rawValue.capitalized }

    struct Look {
        var fill: RGBA?
        var stroke: RGBA
        var text: RGBA
    }

    private static let blue = RGBA(r: 0, g: 0.42, b: 0.85)
    private static let green = RGBA(r: 0.11, g: 0.52, b: 0.24)
    /// In the order of a rainbow, each dark enough for a white canvas and light enough for a black one.
    private static let rainbow = ["Red", "Orange", "Green", "Teal", "Blue", "Purple"].compactMap { name in
        Graph.palette.first { $0.name == name }?.color
    }

    /// The color of a participant and of what they say.
    public func color(of participant: Int) -> RGBA {
        switch self {
        case .spectrum: Self.rainbow[participant % Self.rainbow.count]
        case .ocean: Self.blue
        case .meadow: Self.green
        case .plain: .black
        }
    }

    func box(_ participant: Int) -> Look {
        let color = color(of: participant)
        // Without a fill, black turns white on a dark canvas.
        if self == .plain { return Look(fill: nil, stroke: color, text: color) }
        return Look(fill: color.tint(0.86), stroke: color, text: TemplateBuilder.ink)
    }

    func bar(_ participant: Int) -> Look {
        let color = self == .plain ? RGBA.gray : color(of: participant)
        return Look(fill: color.tint(0.55), stroke: color, text: TemplateBuilder.ink)
    }

    var note: Look {
        Look(fill: TemplateBuilder.Tint.yellow, stroke: RGBA(r: 0.85, g: 0.7, b: 0.3), text: TemplateBuilder.ink)
    }

    /// The frame of a block, and the tag that says what it is.
    var block: Look { Look(fill: TemplateBuilder.Tint.gray, stroke: .gray, text: TemplateBuilder.ink) }

    static let lifeline = RGBA.gray
}

private extension RGBA {
    /// Mixed with white.
    func tint(_ white: Double) -> Self {
        Self(r: r + (1 - r) * white, g: g + (1 - g) * white, b: b + (1 - b) * white)
    }
}
