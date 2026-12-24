import Foundation

/// Ways a file or message can be wrong.
extension Choices {
    /// Mostly numbers that pass for real ones, as a file with any other is turned away before it gets far.
    private static let numbers = [
        "0", "-1", "1", "0.5", "-0.0", "2", "3", "-1000", "100", "20000", "1e5", "1e6", "-1e6", "1e7", "-1e7", "1e-7",
        "1e8", "1e9", "-1e9", "9e9", "-9e9", "9999999999", "4294967295", "1073741824", "1e-300", "5e-324", "255", "360",
    ]
    private static let wildNumbers = [
        "1e10", "1e15", "-1e15", "1e18", "1e150", "-1e150", "1e300", "-1e300", "1.7976931348623157e308", "1e999",
        "4294967296", "9223372036854775807", "-9223372036854775808", "18446744073709551616",
        "1234567890123456789012345678901234567890",
    ]

    private func badNumber() -> String { pick(once(in: 8) ? Self.wildNumbers : Self.numbers) }

    /// The same JSON with a few things changed.
    func damaged(_ data: Data) throws -> Data {
        var tree = try JSONTree(data)
        damage(&tree)
        return tree.data
    }

    func damage(_ tree: inout JSONTree) {
        several(upTo: 5) { _ in
            let count = tree.count
            var at = below(count)
            // Most of what matters in a file is numbers.
            for _ in 0..<2 {
                if case .literal = tree[at] { break }
                at = below(count)
            }
            let other = tree[below(count)]
            tree.edit(at) { damageOne(&$0, other) }
        }
    }

    private func damageOne(_ node: inout JSONTree, _ other: JSONTree) {
        if once(in: 24) {
            node = strange()
            return
        }
        switch (node, other) {
        case (.literal(let old), _): node = .literal(pick([badNumber(), badNumber(), Self.flipped(old)]))
        case (.string, .string) where below(3) > 0: node = other
        case (.string(let text), _): node = .string(damaged(text, below(6)))
        case (.array(let items), .array(let others)):
            node = .array(once(in: 4) ? items + others : damaged(items) { $0 })
        case (.array(let items), _): node = .array(damaged(items) { $0 })
        case (.object, .object) where once(in: 4): node = other
        case (.object(let members), _): node = .object(damaged(members) { ($0.key, $0.value) })
        }
    }

    /// A switch the other way; anything else grows tenfold.
    private static func flipped(_ value: String) -> String {
        ["true": "false", "false": "true", "null": "0"][value] ?? value + (value.contains("e") ? "" : "0")
    }

    private func strange() -> JSONTree {
        switch below(5) {
        case 0: return .literal("null")
        case 1: return .literal("true")
        case 2: return .string(words())
        case 3: return .array([])
        default: return (0..<600).reduce(.object([])) { inner, _ in .array([inner]) }
        }
    }

    private func damaged(_ text: String, _ way: Int) -> String {
        switch way {
        case 0: ""
        case 1: words()
        case 2: String(repeating: text.isEmpty ? "x" : text, count: 1 + below(200))
        case 3: String(text.dropLast(1 + below(4)))
        default:
            pick(["../../../etc/passwd", "\u{0}", "javascript:alert(1)", "https://", "NaN", "custom", "nil", "-1"])
        }
    }

    private func damaged<T>(_ list: [T], _ copy: (T) -> T) -> [T] {
        guard !list.isEmpty else { return list }
        var result = list
        let at = below(list.count)
        switch below(6) {
        case 0: result.remove(at: at)
        case 1: result.insert(copy(list[at]), at: 0)
        case 2: result.swapAt(at, below(list.count))
        case 3: result = Array(result.prefix(at))
        case 4: result.append(contentsOf: repeatElement(copy(list[at]), count: 1 + below(30)))
        default: result.append(contentsOf: repeatElement(copy(list[at]), count: list.count < 200 ? 1 + below(500) : 1))
        }
        return result
    }

    /// Bytes changed without regard for what they mean.
    func damagedBytes(_ data: Data) -> Data {
        var bytes = [UInt8](data)
        several(upTo: 6) { _ in
            guard !bytes.isEmpty else { return }
            let at = below(bytes.count)
            let end = min(bytes.count, at + 1 + below(16))
            switch below(6) {
            case 0: bytes[at] = UInt8(below(256))
            case 1: bytes[at] ^= 1 << UInt8(below(8))
            case 2: bytes.removeSubrange(at...)
            case 3: bytes.insert(contentsOf: bytes[at..<end], at: below(bytes.count))
            case 4: bytes.removeSubrange(at..<end)
            default: for i in at..<end { bytes[i] = pick([0, 0xff, 0x7f, 0x80]) }
            }
        }
        return Data(bytes)
    }

    /// Changes some of the numbers written in a text that is not JSON, such as an SVG or a PDF.
    func damagedNumbers(_ data: Data) -> Data {
        var text = data.text
        several(upTo: 6) { _ in
            let found = text.ranges(of: /[0-9]+(\.[0-9]+)?/)
            guard !found.isEmpty else { return }
            text.replaceSubrange(pick(found), with: badNumber())
        }
        return Data(text.utf8)
    }
}
