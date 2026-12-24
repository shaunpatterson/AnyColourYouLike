/// A key and what is held down with it.
public struct Keystroke: Hashable, Sendable {
    /// A key that writes nothing one could show.
    public enum Special: String, CaseIterable, Sendable {
        case up, down, left, right, enter, delete, escape, tab, space
    }

    public enum Key: Hashable, Sendable {
        /// What it writes with nothing held down.
        case character(Character)
        case special(Special)
    }

    public let key: Key
    public let command: Bool
    public let shift: Bool
    public let option: Bool
    public let control: Bool

    public init(_ key: Key, command: Bool = false, shift: Bool = false, option: Bool = false, control: Bool = false) {
        (self.key, self.command, self.shift) = (key, command, shift)
        (self.option, self.control) = (option, control)
    }

    /// Whether it is held down without Command or Control, so that it means something where there is text.
    public var isBare: Bool { !command && !control }

    /// Whether the system or the canvas needs it, so that no command may take it.
    public var isReserved: Bool {
        switch key {
        case .special(.space), .special(.tab), .special(.escape): true
        case .special(.up), .special(.down), .special(.left), .special(.right):
            // With Command they move through text, and with Control between spaces.
            isBare || !option
        case .special: isBare
        case .character(let character): Self.reserved(command, shift, option, control).contains(character)
        }
    }

    private static func reserved(_ command: Bool, _ shift: Bool, _ option: Bool, _ control: Bool) -> String {
        switch (command, shift, option, control) {
        // Cut, Copy and Paste, and what macOS and iPadOS do in every app. Command-? is Help.
        case (true, false, false, false): "xcvqhmw,`.?"
        case (true, true, false, false): "q345/`"
        case (true, false, true, false): "hmwd"
        // Full screen, the sidebar and locking the screen.
        case (true, false, false, true): "fsq"
        default: ""
        }
    }
}

extension Keystroke: Codable {
    private enum CodingKeys: String, CodingKey { case key, command, shift, option, control }

    /// Special keys are kept by name and the others as what they write, so nothing is mistaken for the other.
    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        let name = try values.decode(String.self, forKey: .key)
        guard let key = Special(rawValue: name).map(Key.special) ?? Self.character(name) else {
            throw DecodingError.dataCorruptedError(forKey: .key, in: values, debugDescription: "No such key")
        }
        func held(_ name: CodingKeys) throws -> Bool { try values.decodeIfPresent(Bool.self, forKey: name) ?? false }
        self.init(
            key, command: try held(.command), shift: try held(.shift), option: try held(.option),
            control: try held(.control))
    }

    public func encode(to encoder: any Encoder) throws {
        var values = encoder.container(keyedBy: CodingKeys.self)
        switch key {
        case .character(let character): try values.encode(String(character), forKey: .key)
        case .special(let special): try values.encode(special.rawValue, forKey: .key)
        }
        for (name, isHeld) in [(CodingKeys.command, command), (.shift, shift), (.option, option), (.control, control)]
        where isHeld {
            try values.encode(true, forKey: name)
        }
    }

    /// The key that writes `text`, if that is one letter, digit or sign.
    public static func character(_ text: String) -> Key? {
        let small = text.lowercased()
        guard small.count == 1, let character = small.first, let scalar = small.unicodeScalars.first else { return nil }
        switch scalar.properties.generalCategory {
        case .control, .format, .privateUse, .surrogate, .unassigned, .spaceSeparator, .lineSeparator,
            .paragraphSeparator:
            return nil
        default: return .character(character)
        }
    }
}
