import Foundation
import Testing

@testable import AnyColourCore

struct SequenceLayoutTests {
    private struct Part {
        let key: String
        let content: Item.Content
        /// The box of what is written there; for an arrow that is beside it.
        let words: Rect?
    }

    private func parts(_ diagram: SequenceDiagram) -> [Part] {
        SequenceMaker.pieces(diagram, .spectrum).map { piece in
            var box: Rect? = Item(content: piece.content).text.isEmpty ? nil : Item(content: piece.content).frame
            if case .connector(let line) = piece.content, let label = line.label {
                let size = SequenceRuler.wrapped(label, Connector.besideStyle, in: line.besideWidth)
                box = line.besideBox(width: size.width, height: Double(size.count) * 17)
            }
            if piece.key == SequencePiece.frameKey { box = nil }
            return Part(key: piece.key, content: piece.content, words: box)
        }
    }

    /// Words that lie on other words, or are crossed by an arrow.
    private func clashes(_ diagram: SequenceDiagram) -> [String] {
        let parts = parts(diagram)
        let words = parts.filter { $0.words != nil }
        var found: [String] = []
        for (i, a) in words.enumerated() {
            guard let box = a.words?.insetBy(0.5) else { continue }
            for b in words[(i + 1)...] where b.words.map(box.intersects) == true {
                found.append("\(a.key) on \(b.key)")
            }
            for line in parts where line.key.hasSuffix(".line") {
                guard case .connector(let connector) = line.content else { continue }
                let corners = connector.polyline
                for (from, to) in zip(corners, corners.dropFirst()) where box.intersects(Rect(from, to)) {
                    found.append("\(line.key) through \(a.key)")
                }
            }
        }
        return found
    }

    @Test func nothingWrittenLiesOnAnythingElse() throws {
        #expect(clashes(try #require(SequenceDiagram(SequenceFixture.login))).isEmpty)
        #expect(clashes(SequenceFixture.everyone).isEmpty)
        #expect(clashes(.example).isEmpty)
        let three = """
            sequenceDiagram
            participant A as Somebody with a very long name indeed
            participant B
            participant C
            Note left of A: At the far left, with more words than fit on one line
            A->>+C: Past the one between, with a good many words that need several lines to be read
            C->>+C: To itself, and that is a long story too, so it needs several lines
            C->>C: x
            C-->>-C: y
            Note over B: Alone, over the one in the middle, which has neighbors
            Note right of B: Between two
            par one
            B->>A: w
            and two
            critical inside
            C->>-B: Back
            option else
            B->>B: Hm
            end
            end
            """
        #expect(clashes(try #require(SequenceDiagram(three))).isEmpty)
    }

    @Test func everythingIsInTheFrame() throws {
        for diagram in [try #require(SequenceDiagram(SequenceFixture.login)), SequenceFixture.everyone] {
            let parts = parts(diagram)
            let frame = try #require(parts.first.map { Item(content: $0.content).frame })
            #expect(frame.x == 0 && frame.y == 0)
            for part in parts.dropFirst() {
                #expect(frame.insetBy(20).encloses(part.words ?? Item(content: part.content).frame), "\(part.key)")
            }
        }
    }

    @Test func arrowsEndAtBarsAndBlocksHoldTheirSteps() throws {
        let diagram = try #require(SequenceDiagram("sequenceDiagram\nloop x\nA->>+B: go\nB-->>-A: back\nend"))
        let all = Dictionary(uniqueKeysWithValues: SequenceMaker.pieces(diagram, .plain).map { ($0.key, $0.content) })
        guard case .connector(let go) = all["1.line"], case .connector(let back) = all["2.line"],
            case .shape(let bar) = all["1.bar"], case .shape(let block) = all["0.block"]
        else {
            Issue.record("a part is missing")
            return
        }
        #expect(go.end.point.x == bar.frame.minX && go.end.point.y == bar.frame.minY)
        #expect(back.start.point.x == bar.frame.minX && back.start.point.y == bar.frame.maxY)
        #expect(go.start.point.y == go.end.point.y && back.dash == .dashed && go.end.arrow)
        #expect(block.frame.insetBy(8).encloses(Item(content: .connector(go)).frame) && block.frame.encloses(bar.frame))
    }

    @Test func aLongDiagramIsSetOutQuicklyAndTheSameEachTime() {
        var diagram = SequenceFixture.everyone
        for _ in 0..<3 { diagram.steps += diagram.steps }
        #expect(diagram.steps.count == 144)
        let clock = ContinuousClock()
        var best = Duration.seconds(1)
        for _ in 0..<5 { best = min(best, clock.measure { _ = SequenceMaker.pieces(diagram, .ocean) }) }
        #expect(best < .milliseconds(100))
        let (a, b) = (SequenceMaker.pieces(diagram, .ocean), SequenceMaker.pieces(diagram, .ocean))
        #expect(a.map(\.key) == b.map(\.key) && a.map(\.content) == b.map(\.content))
        #expect(Set(a.map(\.key)).count == a.count)
    }
}
