import Foundation
import Testing

@testable import AnyColourCore

/// Lines of a sequence diagram that people and chatbots write in passing.
struct SequenceReadingTests {
    private func read(_ lines: String) -> (diagram: SequenceDiagram, problems: [String]) {
        let (diagram, problems) = SequenceDiagram.reading("sequenceDiagram\n" + lines)
        return (diagram, problems.map(\.text))
    }

    private func words(_ diagram: SequenceDiagram) -> [String] {
        diagram.steps.map { step in
            switch step.kind {
            case .message(let message): "\(message.from)>\(message.to) \(message.words)"
            case .note(let note): "\(note.of.joined(separator: "+")): \(note.words)"
            case .open(let block, let words): "\(block) \(words)"
            case .aside(let line): line
            default: "."
            }
        }
    }

    // MARK: Around the diagram

    @Test func whatComesBeforeTheFirstLineIsKept() {
        let (diagram, problems) = SequenceDiagram.reading(
            "```mermaid\n---\ntitle:Hi\n---\n%% by Kim\nsequenceDiagram\nA->>B: x\n```\nHope this helps!")
        #expect(diagram.title == "Hi" && words(diagram) == ["%% by Kim", "A>B x"] && problems.isEmpty)
        #expect(SequenceDiagram("---\ntitle: Hi\n---\nsequenceDiagram\nA->>B: x")?.title == "Hi")
        let bare = SequenceDiagram.reading("```\nA->>B: x\n```")
        #expect(words(bare.diagram) == ["A>B x"] && bare.problems.isEmpty)
        #expect(SequenceDiagram("%% only a remark") == nil && SequenceDiagram("---\nsequenceDiagram") == nil)
    }

    @Test func aTextWithoutEndIsRefusedWithAReason() {
        let (diagram, problems) = SequenceDiagram.reading(String(repeating: "A->>B: x\n", count: 30_000))
        #expect(diagram.isEmpty && problems.map(\.line) == [1] && problems.allSatisfy(\.isError))
    }

    @Test func severalStatementsOnALineAreReadOneByOne() {
        let (diagram, problems) = SequenceDiagram.reading("\nsequenceDiagram; foo; A->>B: a#59;b; B->>A: c")
        #expect(words(diagram) == ["A>B a;b", "B>A c"])
        #expect(problems.map(\.line) == [2])
    }

    // MARK: People

    @Test func peopleAreNamedInManyWays() {
        let (diagram, problems) = read(
            "create actor Bob\nparticipant Kim as\nA->>+B: x\nLoop ->> Web{1}: y\nparticipant\nNote right of Web1: z")
        #expect(diagram.participants.map(\.id) == ["Bob", "Kim", "A", "B", "Loop", "Web1"])
        #expect(diagram.participants.map(\.isActor) == [true, false, false, false, false, false])
        #expect(diagram.name(of: "Kim") == "Kim" && diagram.name(of: "B") == "B")
        #expect(problems.count == 2 && problems.last?.hasPrefix("Line 6: Give the participant a name") == true)
    }

    @Test func whoHasNoRoomIsNamed() {
        let count = SequenceDiagram.participantLimit
        let (diagram, problems) = read((0...count).map { "participant P\($0)" }.joined(separator: "\n"))
        #expect(diagram.participants.count == count)
        #expect(problems.first?.contains("no room for “P\(count)”") == true)
    }

    @Test func aBarEndsOnlyOnceForEachThatBegan() {
        let twice = "A->>+B: 1\nA->>+B: 2\nB->>-A: 3\nB->>-A: 4"
        #expect(read(twice).problems.isEmpty)
        #expect(read(twice + "\ndeactivate B").problems == ["Line 6: B has no bar here that could end."])
        #expect(read("activate").problems == ["Line 2: Say who, as in “activate Server”."])
    }

    // MARK: Steps

    @Test func notesAreAboutAsManyAsTheirSideAllows() {
        let (diagram, problems) = read(
            "Note over A,B,C: 1\nNote left of A,B: 2\nNote right of Web App: 3\nNote over: 4\nNote over A: a<br/><br/>b"
        )
        #expect(words(diagram) == ["A+B: 1", "A: 2", "Web App: 3", "A: a\n\nb"])
        #expect(problems.map { $0.prefix(35) } == ["Line 5: Say whom the note is about,"])
    }

    @Test func aBlockThatIsNotClosedIsClosedAtTheEnd() {
        let (diagram, problems) = read("loop often\nA->>B: x")
        #expect(diagram.isSound && words(diagram) == ["loop often", "A>B x", "."] && problems.count == 1)
    }

    @Test func tooManyStepsAreSaidOnce() {
        let lines = Array(repeating: "A->>B: x", count: SequenceDiagram.stepLimit)
        #expect(read(lines.joined(separator: "\n")).problems.isEmpty)
        #expect(
            read((lines + ["A->>B: y", "A->>B: z"]).joined(separator: "\n")).problems
                == ["Line \(lines.count + 2): This diagram has too many steps."])
    }

    @Test(arguments: [
        ("", 1, 1), (" 5", 5, 1), (" 10 5", 10, 5), (" 0 10", 0, 10), (" 1 2 3", nil, nil), (" -1", nil, nil),
        (" off", nil, nil),
    ])
    func numbersBeginAndGoOnAsAsked(words: String, start: Int?, step: Int?) {
        let (diagram, problems) = SequenceDiagram.reading("sequenceDiagram\nautonumber\(words)\nA->>B: x")
        #expect(diagram.numbering?.start == start && diagram.numbering?.step == step)
        #expect(problems.count == (start == nil ? 1 : 0) && problems.allSatisfy { $0.isError == (words != " off") })
    }

    // MARK: Typed in the builder

    @Test func namesThatLookAlikeInTheTextAreToldApart() {
        var diagram = SequenceDiagram()
        #expect(diagram.addParticipants("Web App, Web-App, Web.App") == ["WebApp", "WebApp2", "WebApp3"])
    }

    @Test func spaceAroundWhatWasTypedIsLeftOut() throws {
        var diagram = SequenceDiagram(title: " Hi ")
        diagram.addParticipants("A, B")
        diagram.participants[0].name = "  Ann "
        var both = SequenceDiagram.Message(from: "A", to: "B", words: " one ")
        (both.isTwoWay, both.tip) = (true, .cross)
        diagram.steps = [.init(.message(both)), .init(.note(.init(.over, of: ["B"], words: "two \n three ")))]
        let editor = Editor(board: Board(title: ""))
        let layer = Layer(name: "Mine")
        editor.change { $0.layers = [Layer(name: "Base"), layer] }
        editor.activeLayer = layer.id
        let frame = try #require(editor.insert(diagram, .spectrum, at: Point(x: 70, y: 90)))
        let box = try #require(editor.item(frame)).frame
        #expect(Point(x: box.x, y: box.y) == Point(x: 70, y: 90))
        #expect(editor.board.items.allSatisfy { $0.meta.layer == layer.id })
        #expect(Set(editor.board.items.map(\.text)).isSuperset(of: ["Hi", "Ann", "one", "two\nthree"]))
        let known = try #require(editor.sequence(in: frame))
        #expect(known.byHand.isEmpty && words(known.diagram) == ["A>B one", "B: two\nthree"])
    }

    /// A board file can say anything, and an open block would not be drawn.
    @Test(arguments: [997, 998, 999, 1_000, 1_001])
    func blocksCloseHoweverLongTheDiagramIs(messages: Int) {
        let said = String(repeating: "A->>B: x\n", count: messages - 2)
        let long = "sequenceDiagram\nloop often\n\(said)opt perhaps\nA->>B: y\nend\nA->>B: z\nend\nopt last\nend"
        let (diagram, problems) = SequenceDiagram.reading(long)
        #expect(diagram.isSound)
        #expect(diagram.steps.count <= SequenceDiagram.stepLimit)
        #expect(problems.filter { $0.message.contains("too many") }.count == 1)
    }

    @Test func aDiagramAsLongAsItMayBeIsReadWhole() {
        let said = String(repeating: "A->>B: x\n", count: SequenceDiagram.stepLimit - 2)
        let (diagram, problems) = SequenceDiagram.reading("sequenceDiagram\nloop often\n\(said)end")
        #expect(diagram.steps.count == SequenceDiagram.stepLimit && diagram.isSound && problems.isEmpty)
    }
}
