import Foundation

/// What participants say to each other. On the wire: one byte naming the kind, then the payload.
public enum CollaborationMessage: Sendable {
    /// A guest's first words.
    case hello(version: Int)
    /// The host's answer; the board follows.
    case welcome(title: String)
    /// The bytes of a picture or attached file. Receivers name it by its own hash.
    case asset(Data)
    case changes(CollaborationState)
    /// The whole board has been sent.
    case ready
    case participants(Int)
    case bye

    public static let version = 1
    /// No message may be longer than this.
    public static let sizeLimit = 100 * 1_024 * 1_024
    /// Enough for a greeting, which is all a stranger may say.
    public static let greetingLimit = 1_024
    private static let titleLimit = 10_000
    private static let participantLimit = 1_000

    private enum Kind: UInt8 { case hello = 1, welcome, asset, changes, ready, participants, bye }

    public func encoded() throws -> Data {
        switch self {
        case .hello(let version): try Self.frame(.hello, version)
        case .welcome(let title): try Self.frame(.welcome, String(title.prefix(Self.titleLimit)))
        case .asset(let data): Data([Kind.asset.rawValue]) + data
        case .changes(let state): try Self.frame(.changes, state)
        case .ready: Data([Kind.ready.rawValue])
        case .participants(let count): try Self.frame(.participants, count)
        case .bye: Data([Kind.bye.rawValue])
        }
    }

    private static func frame(_ kind: Kind, _ payload: some Encodable) throws -> Data {
        var data = Data([kind.rawValue])
        data.append(try JSONEncoder().encode(payload))
        return data
    }

    /// `nil` for anything that is not a well-formed, safe message.
    public init?(_ data: Data) {
        guard data.count <= Self.sizeLimit, let first = data.first, let kind = Kind(rawValue: first) else {
            return nil
        }
        let payload = data.dropFirst()
        switch kind {
        case .asset: self = .asset(Data(payload))
        case .ready where payload.isEmpty: self = .ready
        case .bye where payload.isEmpty: self = .bye
        case .ready, .bye: return nil
        case .hello, .welcome, .changes, .participants:
            guard let message = Self.structured(kind, Data(payload)) else { return nil }
            self = message
        }
    }

    private static func structured(_ kind: Kind, _ payload: Data) -> Self? {
        guard CollaborationCheck.numbersAreBounded(payload) else { return nil }
        func read<T: Decodable>(_ type: T.Type) -> T? { try? JSONDecoder().decode(type, from: payload) }
        return switch kind {
        case .hello: read(Int.self).map { .hello(version: $0) }
        case .welcome: read(String.self).flatMap { $0.count <= titleLimit ? .welcome(title: $0) : nil }
        case .participants:
            read(Int.self).flatMap { (1...participantLimit).contains($0) ? .participants($0) : nil }
        case .changes:
            read(CollaborationState.self).flatMap { CollaborationCheck.isSafe($0) ? .changes($0) : nil }
        case .asset, .ready, .bye: nil
        }
    }
}

/// Peers can send anything. Nothing gets near the board that could crash or wedge the app.
enum CollaborationCheck {
    private static let lifeLimit = 1 << 30
    private static let extent = 1e7
    private static let cellLimit = 200_000
    /// Digits before the decimal point, exponent included: enough for dates and random seeds.
    private static let magnitudeLimit = 10

    /// Whether every number in a JSON text is below ten thousand million.
    static func numbersAreBounded(_ json: Data) -> Bool {
        var scanner = Scanner()
        for byte in json {
            guard scanner.take(byte) else { return false }
        }
        return true
    }

    private struct Scanner {
        private var inString = false
        private var escaped = false
        private var digits = 0
        private var exponent = 0
        private var part = Part.whole

        private enum Part { case whole, fraction, exponent, negativeExponent }

        private mutating func text(_ byte: UInt8) {
            if escaped {
                escaped = false
            } else if byte == UInt8(ascii: "\\") {
                escaped = true
            } else {
                inString = byte != UInt8(ascii: "\"")
            }
        }

        mutating func take(_ byte: UInt8) -> Bool {
            if inString {
                text(byte)
                return true
            }
            switch byte {
            case UInt8(ascii: "0")...UInt8(ascii: "9"): digit(Int(byte - UInt8(ascii: "0")))
            case UInt8(ascii: "."): part = .fraction
            case UInt8(ascii: "e"), UInt8(ascii: "E"): if digits > 0 { part = .exponent }
            case UInt8(ascii: "-"): if part == .exponent { part = .negativeExponent }
            case UInt8(ascii: "+"): break
            default:
                (digits, exponent, part) = (0, 0, .whole)
                inString = byte == UInt8(ascii: "\"")
            }
            return digits + exponent <= magnitudeLimit
        }

        private mutating func digit(_ value: Int) {
            switch part {
            case .whole: digits += 1
            case .exponent: exponent = min(exponent * 10 + value, 1_000)
            case .fraction, .negativeExponent: break
            }
        }
    }

    static func isSafe(_ state: CollaborationState) -> Bool {
        let strokeCells = state.strokes.values.reduce(0) { $0 + $1.cells.count }
        guard state.items.cells.count + strokeCells + state.layers.cells.count + state.scenes.cells.count <= cellLimit
        else { return false }
        return state.items.cells.values.allSatisfy { isSound($0) && ($0.value.map(isSafe) ?? true) }
            && state.strokes.values.allSatisfy {
                $0.cells.values.allSatisfy { isSound($0) && ($0.value.map(isSafe) ?? true) }
            }
            && state.layers.cells.values.allSatisfy(isSound)
            && state.scenes.cells.values.allSatisfy { isSound($0) && ($0.value.map { isSafe($0.rect) } ?? true) }
    }

    static func isSound(
        _ cell: CollaborationCell<some Codable & Equatable & Sendable, some Codable & Equatable & Sendable>
    ) -> Bool {
        (1...lifeLimit).contains(cell.life) && cell.position.count <= CollaborationOrder.depthLimit
            && cell.stamp.clock >= 0 && cell.moved.clock >= 0 && cell.isAlive == (cell.value != nil)
    }

    /// The same for an item that is whole, ink and all.
    static func isSafe(_ item: Item) -> Bool {
        if case .ink(let strokes) = item.content { return !strokes.isEmpty && strokes.allSatisfy(isSafe) }
        return isSafe(CollaborationItem(item))
    }

    /// A transform can throw ordinary points arbitrarily far.
    private static func isSafe(_ stroke: Stroke) -> Bool {
        !stroke.points.isEmpty && isSafe(stroke.bounds)
    }

    private static func isSafe(_ item: CollaborationItem) -> Bool {
        switch item.content {
        case .ink(let strokes): strokes.isEmpty
        case .connector(let line): isSafe(Item(content: .connector(line)).frame)
        case .table(let table): isSafe(table) && isSafe(table.frame)
        case .picture(let picture): BoardStore.isObjectName(picture.asset) && isSafe(picture.frame)
        case .file(let card): BoardStore.isObjectName(card.asset) && isSafe(card.frame)
        case .shape, .sticky, .text, .link, .board: isSafe(Item(content: item.content).frame)
        }
    }

    /// Drawing indexes `cells` by row and column, so a table that lies about its size would crash.
    private static func isSafe(_ table: Table) -> Bool {
        let (count, overflow) = table.rows.multipliedReportingOverflow(by: table.columns)
        return table.rows > 0 && table.columns > 0 && !overflow && count == table.cells.count
            && table.frame.width > 0 && table.frame.height > 0
    }

    /// Whether something is where people and their devices can get at it.
    static func isInReach(_ rect: Rect) -> Bool { isSafe(rect) }

    private static func isSafe(_ rect: Rect) -> Bool {
        abs(rect.x) <= extent && abs(rect.y) <= extent && (0...extent).contains(rect.width)
            && (0...extent).contains(rect.height)
    }
}

extension CollaborationState {
    /// Names of the files its items refer to.
    var assets: Set<String> {
        let items = items.cells.values.compactMap { cell in cell.value.map { Item(content: $0.content) } }
        // `Board.assets` is the one list of which items keep files.
        return Set(Board(title: "", items: items).assets)
    }

    /// The same changes in pieces small enough to send.
    func parts(of size: Int) -> [Self] {
        var parts: [Self] = []
        var part = Self()
        var used = 0
        func add(_ weight: Int, _ put: (inout Self) -> Void) {
            if used > 0, used + weight > size {
                parts.append(part)
                (part, used) = (Self(), 0)
            }
            put(&part)
            used += weight
        }
        add(512) { $0.fields = fields }
        for cell in items.cells.values {
            add(Self.weight(of: cell.value)) { $0.items.join(cell) }
        }
        for (id, list) in strokes {
            for cell in list.cells.values {
                let points = cell.value.map { $0.points.count + ($0.mask?.elements.count ?? 0) } ?? 0
                add(512 + points * 160) { $0.strokes[id, default: CollaborationList()].join(cell) }
            }
        }
        for cell in layers.cells.values { add(512) { $0.layers.join(cell) } }
        for cell in scenes.cells.values { add(512) { $0.scenes.join(cell) } }
        parts.append(part)
        return parts
    }

    private static func weight(of item: CollaborationItem?) -> Int {
        guard let item else { return 256 }
        var weight = 1_024 + Item(content: item.content).text.utf8.count * 2
        if let formatting = item.content.formatting {
            weight += formatting.runs.count * 512 + formatting.lines.count * 64
        }
        if case .shape(let shape) = item.content { weight += (shape.path?.count ?? 0) * 128 }
        return weight
    }
}
