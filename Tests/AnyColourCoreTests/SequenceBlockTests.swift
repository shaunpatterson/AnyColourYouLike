import Foundation
import Testing

@testable import AnyColourCore

/// The frames around steps, and what they say.
struct SequenceBlockTests {
    private func parts(_ lines: String) -> [String: Item] {
        let diagram = SequenceDiagram.reading("sequenceDiagram\n" + lines).diagram
        let pieces = SequenceMaker.pieces(diagram, .spectrum)
        return Dictionary(uniqueKeysWithValues: pieces.map { ($0.key, Item(content: $0.content)) })
    }

    private func box(_ key: String, _ parts: [String: Item]) throws -> Rect { try #require(parts[key]).frame }

    @Test func aFrameHoldsItsStepsAndTheFramesInIt() throws {
        let all = parts(
            """
            A->>B: before
            loop often
            A->>B: one
            alt yes
            B->>B: two
            else no
            Note right of B: three
            end
            end
            A->>B: after
            """)
        let (outer, inner) = try (box("1.block", all), box("3.block", all))
        #expect(outer.insetBy(6).encloses(inner))
        for (key, frame) in [("2.line", outer), ("4.line", inner), ("6.note", inner)] {
            #expect(try frame.insetBy(3).encloses(box(key, all)), "\(key)")
        }
        #expect(try outer.minY > box("0.line", all).maxY + 4 && box("9.line", all).minY > outer.maxY + 10)
        #expect(outer.minX > 20)
        // What each part is stands in the corner where it begins.
        #expect(["1.tag", "3.tag", "5.tag"].map { all[$0]?.text } == ["Repeat: often", "If: yes", "Otherwise: no"])
        let (tag, rule) = try (box("5.tag", all), box("5.rule", all))
        #expect(try box("1.tag", all).x == outer.x && box("1.tag", all).y == outer.y)
        #expect(tag.x == inner.x && tag.y == rule.minY && rule.minX == inner.minX && rule.maxX == inner.maxX)
        #expect(try box("4.line", all).maxY + 4 < rule.minY && tag.maxY < box("6.note", all).minY)
        #expect(try box("3.tag", all).minY >= box("2.line", all).maxY + 8)
        guard case .connector(let line) = all["5.rule"]?.content else { return }
        #expect(line.dash == .dashed)
    }

    @Test func aFrameIsWideEnoughForWhatItSaysAndNeverEmpty() throws {
        let words = "until everybody has had enough of it"
        let all = parts("participant A\nparticipant B\nloop \(words)\nA->>A: x\nend\nopt\nend")
        let (tag, frame) = try (box("0.tag", all), box("0.block", all))
        #expect(tag.width > 6 * Double(words.count) && frame.maxX > tag.maxX)
        let empty = try box("3.block", all)
        #expect(all["3.tag"]?.text == "Maybe" && empty.minY > frame.maxY)
        #expect(try empty.minX < box("@A.life", all).x && empty.maxX > box("@B.life", all).x)
        #expect(try empty.maxY < box("@A.life", all).maxY && empty.height > 20)
    }

    @Test(arguments: ["A->>A: Look it up in the book", "Note right of A: Kept for a week"])
    func whatIsBesideTheLinesIsInTheFrameToo(step: String) throws {
        let all = parts("opt\n\(step)\nend")
        let frame = try box("0.block", all)
        guard case .connector(let line) = all["1.line"]?.content else {
            #expect(try frame.insetBy(5).encloses(box("1.note", all)))
            return
        }
        let width = SequenceRuler.natural(line.label ?? "", SequenceSize.words)
        #expect(frame.insetBy(5).encloses(line.besideBox(width: width, height: 17)))
    }

    @Test(arguments: ["loop x", "else x", "end"])
    func aBarThatBeginsInAnotherPartBeginsThere(edge: String) throws {
        let all = parts("alt\nA->>B: 1\n\(edge)\nactivate B\nB->>A: 2\ndeactivate B")
        #expect(try box("3.bar", all).minY > box("1.line", all).maxY + 4)
    }

    @Test(arguments: [("rgb(255, 0, 51)", [1, 0, 0.2]), ("rgba(0, 300, 102, 0.9)", [0, 1, 0.4])])
    func shadeHasItsColorAndNoWords(words: String, color: [Double]) throws {
        let all = parts("rect \(words)\nA->>B: x\nend")
        guard case .shape(let shape) = all["0.block"]?.content else { throw CocoaError(.featureUnsupported) }
        let fill = try #require(shape.fill)
        #expect(zip([fill.r, fill.g, fill.b], color).allSatisfy { abs($0 - $1) < 0.01 })
        #expect(fill.a > 0.1 && fill.a < 0.6, "words behind it can be read")
        #expect(shape.stroke == nil && all["0.tag"] == nil)
    }

    @Test func shadeInAnUnknownColorCanStillBeSeen() throws {
        guard case .shape(let shape) = parts("rect sky\nA->>B: x\nend")["0.block"]?.content else { return }
        let fill = try #require(shape.fill)
        #expect(fill.a > 0.1 && min(fill.r, fill.g, fill.b) < 0.8 && max(fill.r, fill.g, fill.b) <= 1)
    }

    @Test(arguments: SequenceTheme.allCases)
    func wordsOnAColorStayDarkInDarkMode(theme: SequenceTheme) throws {
        let text = "sequenceDiagram\nactor A\nA->>B: x\nA->>A: x\nalt y\nNote over A: z\nelse\nend"
        let pieces = SequenceMaker.pieces(try #require(SequenceDiagram(text)), theme)
        for piece in pieces {
            guard case .shape(let shape) = piece.content else { continue }
            #expect(shape.fill == nil || shape.text.isEmpty || shape.textStyle.color != .black, "\(piece.key)")
            if piece.key == "@A.figure" { #expect((shape.fill == nil) != (shape.stroke == nil)) }
            if piece.key == SequencePiece.frameKey { #expect(shape.fill == nil, "the grid shows through") }
        }
        let said = pieces.compactMap(\.about)
        for words in ["from A to B", "A to itself", "Around the steps of “If: y”"] { #expect(said.contains(words)) }
    }

    @Test func everybodyHasAColorOfTheirOwn() {
        #expect(Set((0..<6).map(SequenceTheme.spectrum.color)).count == 6)
    }

    @Test func aFigureIsTheSameOnBothSides() throws {
        guard case .shape(let shape) = parts("actor A\nA->>B: x")["@A.figure"]?.content else { return }
        let points = try #require(shape.path).flatMap { element -> [Point] in
            switch element {
            case .move(let x, let y), .line(let x, let y): [Point(x: x, y: y)]
            case .cubic(let ax, let ay, let bx, let by, let x, let y):
                [Point(x: ax, y: ay), Point(x: bx, y: by), Point(x: x, y: y)]
            default: []
            }
        }
        #expect(points.count > 10 && points.allSatisfy { (0...1).contains($0.x) && (0...1).contains($0.y) })
        for point in points {
            #expect(points.contains { $0.distance(to: Point(x: 1 - point.x, y: point.y)) < 1e-9 }, "\(point)")
        }
    }

    @Test(arguments: SequenceTheme.allCases)
    func namesCanBeReadOnTheirBoxes(theme: SequenceTheme) {
        for person in 0..<8 {
            let look = theme.box(person)
            #expect((look.fill == nil) == (theme == .plain))
            for part in [look.fill, theme.bar(person).fill].compactMap(\.self) {
                #expect([part.r, part.g, part.b].allSatisfy { (0.4...1).contains($0) })
            }
            guard let fill = look.fill else { continue }
            #expect(min(fill.r, fill.g, fill.b) > 0.8 && look.text != look.stroke)
        }
    }
}
