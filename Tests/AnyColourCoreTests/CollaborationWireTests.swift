import Foundation
import Testing

@testable import AnyColourCore

private let sample = Board(
    title: "t", items: [Item(content: .shape(Shape(kind: .star, frame: Rect(x: 0, y: 0, width: 50, height: 50))))])

private struct Scramble: RandomNumberGenerator {
    var state: UInt64
    mutating func next() -> UInt64 {
        state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
        return state >> 1 | state << 63
    }
}

/// What goes over the connection, and what is refused.
struct CollaborationWireTests {
    @Test func everyKindOfMessageSurvivesTheWire() throws {
        let messages: [CollaborationMessage] = [
            .hello(version: 1), .welcome(title: "Plans \"2027\" 🗺"), .asset(Data([0, 1, 2])), .ready,
            .participants(3), .bye,
        ]
        for message in messages {
            let data = try message.encoded()
            let again = try #require(CollaborationMessage(data))
            #expect(try again.encoded() == data)
        }
    }

    @Test(arguments: [
        "", "\u{0}", "\u{9}", "\u{1}", "\u{1}\"one\"", "\u{2}7", "\u{4}{", "\u{4}[]", "\u{5}x", "\u{6}0",
        "\u{6}-4", "\u{6}100000", "\u{6}12345678901", "\u{6}1e99", "\u{7}x",
    ])
    func malformedMessagesAreRefused(_ text: String) {
        #expect(CollaborationMessage(Data(text.utf8)) == nil)
    }

    @Test func randomBytesAndDamagedMessagesNeverCrash() throws {
        var random = Scramble(state: 7)
        let good = try CollaborationMessage.changes(CollaborationDocument(sharing: sample).state).encoded()
        for _ in 0..<400 {
            var bytes = Array(good)
            for _ in 0..<Int.random(in: 1...6, using: &random) {
                bytes[Int.random(in: 1..<bytes.count, using: &random)] = .random(in: 0...255, using: &random)
            }
            if case .changes(let state) = CollaborationMessage(Data(bytes)) {
                var document = CollaborationDocument()
                document.merge(state)
                _ = document.board(keeping: Board(title: ""))
            }
            _ = CollaborationMessage(Data((0..<20).map { _ in .random(in: 0...255, using: &random) }))
        }
    }

    @Test func boardsThatCouldCrashTheReceiverAreRefused() throws {
        var lying = Table(frame: Rect(x: 0, y: 0, width: 10, height: 10), rows: 2, columns: 2)
        lying.rows = 1_000
        var hostile: [Item.Content] = [
            .table(lying),
            .picture(Picture(frame: Rect(x: 0, y: 0, width: 10, height: 10), asset: "../../library.json")),
            .file(FileCard(frame: Rect(x: 0, y: 0, width: 10, height: 10), asset: "abc", name: "x")),
            .shape(Shape(kind: .star, frame: Rect(x: 0, y: 0, width: -5, height: 10))),
            .sticky(Sticky(frame: Rect(x: 0, y: 0, width: 1e9, height: 10))),
        ]
        let points = [0.0, 1].map { x in
            StrokePoint(
                x: x, y: 0, timeOffset: 0, width: 4, height: 4, opacity: 1, force: 1, azimuth: 0, altitude: 1,
                secondaryScale: 1, threshold: 0)
        }
        var flung = Stroke(inkType: "com.apple.ink.pen", color: .black, createdAt: 0, randomSeed: 1, points: points)
        flung.transform.a = 1e9
        var empty = flung
        empty.points = []
        var none = Table(frame: Rect(x: 0, y: 0, width: 10, height: 10), rows: 1, columns: 1)
        (none.rows, none.columns) = (-1, -1)
        var flat = Table(frame: Rect(x: 0, y: 0, width: 10, height: 0), rows: 1, columns: 1)
        hostile.append(contentsOf: [.table(none), .table(flat)])
        (flat.frame.width, flat.frame.height) = (0, 10)
        hostile.append(contentsOf: [
            .table(flat), .sticky(Sticky(frame: Rect(x: 0, y: -1e9, width: 10, height: 10))),
            .sticky(Sticky(frame: Rect(x: 0, y: 0, width: 10, height: 1e9))),
        ])
        for content in hostile + [.ink([flung]), .ink([empty])] {
            let state = CollaborationDocument(sharing: Board(title: "t", items: [Item(content: content)])).state
            #expect(CollaborationMessage(try CollaborationMessage.changes(state).encoded()) == nil)
        }
        var endless = CollaborationDocument(sharing: sample).state
        let cell = try #require(endless.items.cells.values.first)
        var forged = cell
        forged.life = 1 << 40
        endless.items.join(forged)
        #expect(CollaborationMessage(try CollaborationMessage.changes(endless).encoded()) == nil)
    }

    /// Honest devices never write two values under one stamp, but everybody has to end up with the same one.
    @Test func forgedChangesWithOneStampGiveTheSameBoardInAnyOrder() {
        var (forged, other) = (sample, sample)
        forged.title = "forged"
        forged.items[0].locked = true
        other.title = "other"
        let peer = UUID()
        let states = [sample, forged, other].map { CollaborationDocument(sharing: $0, peer: peer).state }
        var (forwards, backwards) = (CollaborationState(), CollaborationState())
        for state in states { forwards.join(state) }
        for state in states.reversed() { backwards.join(state) }
        #expect(forwards.fields == backwards.fields)
        #expect(forwards.items.ordered.map(\.value) == backwards.items.ordered.map(\.value))
    }

    /// The strokes hold how ink is turned, so a board file has nowhere to keep another turn.
    @Test func inkSaidToBeTurnedIsTheSameAfterSaving() async throws {
        let turned = Item(content: .ink([sharedStroke(0, seed: 1)]), rotation: 2)
        let document = CollaborationDocument(sharing: Board(title: "t", items: [turned]))
        let received = document.board(keeping: Board(title: ""))
        let url = FileManager.default.temporaryDirectory.appending(path: "\(UUID()).anycolour")
        defer { try? FileManager.default.removeItem(at: url) }
        try await BoardStore(url: url).save(received)
        #expect(try await BoardStore(url: url).load() == received)
    }

    /// Huge numbers crash decoders and drawing. In words they are harmless, and small fractions are common.
    @Test(arguments: [
        ("[1234567890,-1234567890,1e9,12E8]", true), ("[0.12345678901234,1.5e-300,2e-7,3]", true),
        (#"{"a":"12345678901","b":"e99\" 12345678901"}"#, true), ("[12345678901]", false), ("[-1e10]", false),
        ("[1E99]", false), ("[1e+99]", false), ("[123456e5]", false), ("[1.5e-3,12345678901]", false),
        (#"["a\\",12345678901]"#, false), (#"["1","",1e77]"#, false), ("[1e12345678901234567890]", false),
    ])
    func onlyNumbersOfASensibleSizeAreRead(json: String, isFine: Bool) {
        #expect(CollaborationCheck.numbersAreBounded(Data(json.utf8)) == isFine)
    }

    @Test func forgedHistoriesAreRefused() throws {
        let honest = CollaborationDocument(sharing: sample).state
        let cell = try #require(honest.items.cells.values.first)
        typealias Cell = CollaborationCell<UUID, CollaborationItem>
        let forgeries: [(inout Cell) -> Void] = [
            { $0.life = 0 }, { $0.life = 2 }, { $0.value = nil }, { $0.stamp.clock = -1 }, { $0.moved.clock = -1 },
            { $0.position = Array(repeating: 1, count: 65) },
        ]
        #expect(CollaborationCheck.isSafe(honest))
        for forge in forgeries {
            var forged = cell
            forge(&forged)
            var state = CollaborationState()
            state.items = CollaborationList([forged])
            #expect(!CollaborationCheck.isSafe(state))
        }
    }

    @Test func everythingABoardCanHoldArrivesInPiecesThatAreNotTooLarge() throws {
        let frame = Rect(x: -5, y: -5, width: 90, height: 40)
        let hash = String(repeating: "a", count: 64)
        var board = Board(title: "all", layers: [Layer(name: "l")])
        board.scenes = [BoardScene(name: "s", rect: frame)]
        var path = Shape(kind: .custom, frame: frame)
        path.path = (0..<400).map { .line(x: Double($0) / 7, y: Double($0) / 3) }
        board.items = [
            .shape(path), .sticky(Sticky(frame: frame)), .text(TextBox(frame: frame, text: "words")),
            .picture(Picture(frame: frame, asset: hash)), .table(Table(frame: frame, rows: 1, columns: 1)),
            .link(LinkCard(frame: frame, url: "u", title: "t")), .file(FileCard(frame: frame, asset: hash, name: "n")),
            .board(BoardCard(frame: frame, board: UUID(), title: "t")),
            .connector(Connector(start: .init(point: .zero), end: .init(point: Point(x: 9, y: 0)))),
        ].map { Item(content: $0) }
        let line = (0..<100).map { Point(x: Double($0) / 7, y: Double($0) / 3) }
        for n in 0..<60 {
            var stroke = pen(line)
            stroke.randomSeed = UInt32(n)
            board.items.append(Item(content: .ink([stroke])))
        }
        for _ in 0..<30 {
            board.items.append(Item(content: .shape(path)))
            board.items.append(
                Item(content: .text(TextBox(frame: frame, text: String(repeating: "word ", count: 2_000)))))
        }
        var host = Replica(sharing: board)
        host.edit { e in
            e.selection = [e.board.items[1].id, e.board.items[20].id]
            e.delete()
        }
        let size = 20_000
        // What a session leaves between the size it asks for and the most it can send.
        let limit = size * CollaborationMessage.sizeLimit / (8 * 1_024 * 1_024)
        var guest = CollaborationState()
        for part in host.document.state.parts(of: size) {
            #expect(try CollaborationMessage.changes(part).encoded().count < limit)
            guest.join(try overTheWire(part))
        }
        #expect(guest == host.document.state)
    }
}
