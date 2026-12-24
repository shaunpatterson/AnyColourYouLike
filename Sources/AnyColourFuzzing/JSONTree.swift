import Foundation

/// A JSON text taken apart, so that it can be damaged in ways that still parse.
indirect enum JSONTree {
    /// A number, `true`, `false` or `null`, as it is written.
    case literal(String)
    case string(String)
    case array([Self])
    case object([(key: String, value: Self)])

    init(_ data: Data) throws {
        self.init(any: try JSONSerialization.jsonObject(with: data, options: .fragmentsAllowed))
    }

    private init(any value: Any) {
        switch value {
        case let text as String: self = .string(text)
        // Foundation tells true from 1 in no other way.
        // swiftlint:disable:next legacy_objc_type
        case let number as NSNumber:
            let isBool = CFGetTypeID(number) == CFBooleanGetTypeID()
            self = .literal(isBool ? (number.boolValue ? "true" : "false") : number.stringValue)
        case let list as [Any]: self = .array(list.map(Self.init(any:)))
        case let object as [String: Any]:
            // Sorted, as a dictionary has a different order in every process.
            self = .object(object.sorted { $0.key < $1.key }.map { ($0.key, Self(any: $0.value)) })
        default: self = .literal("null")
        }
    }

    var data: Data {
        var text = ""
        append(to: &text)
        return Data(text.utf8)
    }

    private func append(to text: inout String) {
        switch self {
        case .literal(let value): text += value
        case .string(let value): Self.quote(value, to: &text)
        case .array(let items):
            text += "["
            for (i, item) in items.enumerated() {
                if i > 0 { text += "," }
                item.append(to: &text)
            }
            text += "]"
        case .object(let members):
            text += "{"
            for (i, member) in members.enumerated() {
                if i > 0 { text += "," }
                Self.quote(member.key, to: &text)
                text += ":"
                member.value.append(to: &text)
            }
            text += "}"
        }
    }

    private static func quote(_ value: String, to text: inout String) {
        text += "\""
        for scalar in value.unicodeScalars {
            switch scalar {
            case "\"": text += "\\\""
            case "\\": text += "\\\\"
            case _ where scalar.value < 0x20: text += String(format: "\\u%04x", scalar.value)
            default: text.unicodeScalars.append(scalar)
            }
        }
        text += "\""
    }

    /// How many values there are, itself included.
    var count: Int {
        switch self {
        case .literal, .string: 1
        case .array(let items): items.reduce(1) { $0 + $1.count }
        case .object(let members): members.reduce(1) { $0 + $1.value.count }
        }
    }

    subscript(_ index: Int) -> Self {
        var found = self
        var copy = self
        copy.edit(index) { found = $0 }
        return found
    }

    /// Changes the value that is `index` places into the text.
    mutating func edit(_ index: Int, _ body: (inout Self) -> Void) {
        var left = index
        visit(&left, body)
    }

    private mutating func visit(_ left: inout Int, _ body: (inout Self) -> Void) {
        if left == 0 { body(&self) }
        left -= 1
        switch self {
        case .literal, .string: break
        case .array(var items):
            guard left >= 0 else { return }
            for i in items.indices where left >= 0 { items[i].visit(&left, body) }
            self = .array(items)
        case .object(var members):
            guard left >= 0 else { return }
            for i in members.indices where left >= 0 { members[i].value.visit(&left, body) }
            self = .object(members)
        }
    }

    /// Changes the values of every member called `key`, wherever it is.
    mutating func editAll(_ key: String, _ body: (inout Self) -> Void) {
        switch self {
        case .literal, .string: break
        case .array(var items):
            for i in items.indices { items[i].editAll(key, body) }
            self = .array(items)
        case .object(var members):
            for i in members.indices {
                if members[i].key == key { body(&members[i].value) }
                members[i].value.editAll(key, body)
            }
            self = .object(members)
        }
    }
}
