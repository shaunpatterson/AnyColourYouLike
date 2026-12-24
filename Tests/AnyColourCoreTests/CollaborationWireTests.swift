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
        let hostile: [Item.Content] = [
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
}
