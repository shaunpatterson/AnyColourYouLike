import Foundation

/// A command as far as its key goes.
public struct KeyedCommand: Equatable, Sendable {
    /// Stays the same whatever the command is called at the moment.
    public let name: String
    /// The key it has unless another is chosen.
    public let standard: Keystroke?
    /// Whether the system has a say in it, so that no other can be chosen.
    public let isFixed: Bool

    public init(name: String, standard: Keystroke?, isFixed: Bool = false) {
        (self.name, self.standard, self.isFixed) = (name, standard, isFixed)
    }
}

/// Why a command cannot have a key.
public enum KeyRefusal: Equatable, Sendable {
    case taken(Keystroke, by: String)
    case reserved(Keystroke)
    /// Nothing can be made of it.
    case unknown
}

/// The keys a person chose for commands. A command without a choice has its standard key.
public struct KeyChoices: Equatable, Sendable {
    public enum Choice: Equatable, Sendable {
        case key(Keystroke)
        case noKey
    }

    public private(set) var all: [String: Choice] = [:]

    public init() {}

    /// The key that works for a command now. A standard key gives way to one somebody chose, for a command that was
    /// not there at the time, such as one from a newer version.
    public func key(of command: KeyedCommand) -> Keystroke? {
        if command.isFixed { return command.standard }
        switch all[command.name] {
        case .key(let key): return key
        case .noKey: return nil
        case nil: return command.standard.flatMap { all.values.contains(.key($0)) ? nil : $0 }
        }
    }

    /// Gives `command` the first of `keys`, unless another has it. The rest are the same press written otherwise, as
    /// Shift-Command-= is Command-+. When it is refused nothing changes.
    public mutating func give(
        _ keys: [Keystroke], to command: KeyedCommand, among commands: [KeyedCommand]
    ) -> KeyRefusal? {
        guard let key = keys.first else { return .unknown }
        if let standard = command.standard, keys.contains(standard) { return restore(command, among: commands) }
        if keys.contains(where: \.isReserved) { return .reserved(key) }
        if let other = holder(of: keys, besides: command, among: commands) { return .taken(key, by: other) }
        all[command.name] = .key(key)
        return nil
    }

    /// Goes back to the standard key, unless another command has been given that.
    public mutating func restore(_ command: KeyedCommand, among commands: [KeyedCommand]) -> KeyRefusal? {
        if let key = command.standard, let other = holder(of: [key], besides: command, among: commands) {
            return .taken(key, by: other)
        }
        all[command.name] = nil
        return nil
    }

    public mutating func remove(_ command: KeyedCommand) {
        all[command.name] = command.standard == nil ? nil : .noKey
    }

    public mutating func restoreAll() { all = [:] }

    private func holder(of keys: [Keystroke], besides command: KeyedCommand, among commands: [KeyedCommand]) -> String?
    {
        let shown = commands.first { other in
            guard other.name != command.name, let taken = key(of: other), keys.contains(taken) else { return false }
            // Two that have the same key from the start are never both possible.
            return taken != other.standard || taken != command.standard
        }
        // Or a command that is not in the menus just now.
        return shown?.name
            ?? all.first { name, choice in
                name != command.name && keys.contains { choice == .key($0) }
            }?.key
    }
}

extension KeyChoices: Codable {
    private struct Name: CodingKey {
        let stringValue: String
        let intValue: Int? = nil

        init(stringValue: String) { self.stringValue = stringValue }
        init?(intValue _: Int) { nil }
    }

    /// What makes no sense is passed over, and those commands have their standard keys.
    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: Name.self)
        for name in values.allKeys.sorted(by: { $0.stringValue < $1.stringValue }) {
            if (try? values.decodeNil(forKey: name)) == true {
                all[name.stringValue] = .noKey
            } else if let key = try? values.decode(Keystroke.self, forKey: name), !key.isReserved,
                !all.values.contains(.key(key))
            {
                all[name.stringValue] = .key(key)
            }
        }
    }

    public func encode(to encoder: any Encoder) throws {
        var values = encoder.container(keyedBy: Name.self)
        for (name, choice) in all {
            switch choice {
            case .key(let key): try values.encode(key, forKey: Name(stringValue: name))
            case .noKey: try values.encodeNil(forKey: Name(stringValue: name))
            }
        }
    }
}
