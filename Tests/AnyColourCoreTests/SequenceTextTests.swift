import Foundation
import Testing

@testable import AnyColourCore

struct SequenceTextTests {
    private func messages(_ diagram: SequenceDiagram) -> [SequenceDiagram.Message] {
        diagram.steps.compactMap { if case .message(let message) = $0.kind { message } else { nil } }
    }

    private func problems(_ text: String) -> [String] { SequenceDiagram.reading(text).problems.map(\.text) }

    @Test func whatAChatbotWritesIsReadAndWrittenBackTheSame() throws {
        let diagram = try #require(SequenceDiagram("```mermaid\n\(SequenceFixture.login)```"))
        #expect(diagram.title == "Sign In with OAuth" && diagram.numbering == .init())
        #expect(diagram.participants.map(\.name) == ["User", "Photo App", "Sign-In Service", "Photo Server"])
        #expect(diagram.participants.map(\.isActor) == [true, false, false, false])
        #expect(messages(diagram).count == 13 && diagram.steps.count == 24)
        #expect(SequenceDiagram.reading(SequenceFixture.login).problems.isEmpty)
        #expect(diagram.text == SequenceFixture.login)
        #expect(SequenceDiagram(diagram.text) == diagram)
    }

    @Test func everyKindOfArrowComesBack() throws {
        let signs = ["->", "-->", "->>", "-->>", "-x", "--x", "-)", "--)", "<<->>", "<<-->>"]
        let text = signs.map { "A\($0)B: \($0.count)" }.joined(separator: "\n")
        let made = messages(try #require(SequenceDiagram("sequenceDiagram\n" + text)))
        #expect(made.map(\.isDashed) == [false, true, false, true, false, true, false, true, false, true])
        #expect(made.map(\.tip) == [.bare, .bare, .filled, .filled, .cross, .cross, .open, .open, .filled, .filled])
        #expect(made.map(\.isTwoWay) == Array(repeating: false, count: 8) + [true, true])
        #expect(made.map(SequenceArrow.sign) == signs)
    }

    @Test func namesMayHaveSpacesDashesAndAnyLetters() throws {
        let diagram = try #require(
            SequenceDiagram(
                "sequenceDiagram\nWeb App->>api-x-1: a - b -> c\nNote over Web App, Zoë: 你好\nend user->>Zoë: hm"))
        #expect(diagram.participants.map(\.id) == ["Web App", "api_x_1", "Zoë", "end_user"])
        #expect(messages(diagram).first?.words == "a - b -> c")
        #expect(SequenceDiagram(diagram.text) == diagram)
    }

    @Test(arguments: [
        "Save; close", "50% #1 <b>", "two\nlines", "two\n\nparts", "a<br>b", "wrap: it", "->> B: x", "#35;",
        "colon: here", "", "%% no",
        "a &amp; b #lt; c", "🎉 done",
    ])
    func wordsWithSignsOfTheLanguageComeBack(words: String) {
        var diagram = SequenceDiagram(title: words.replacing("\n", with: " "))
        diagram.addParticipants("A, B")
        diagram.participants[0].name = "x\(words)"
        diagram.steps = [
            .init(.open(.alt, words: words)), .init(.message(.init(from: "A", to: "B", words: words))),
            .init(.branch(words: words)), .init(.note(.init(.over, of: ["A", "B"], words: words))), .init(.close),
        ]
        let (read, problems) = SequenceDiagram.reading(diagram.text)
        #expect(read == diagram && problems.isEmpty, "\(diagram.text)")
    }

    @Test func commentsAndLinksAreKeptThoughNothingShowsThem() throws {
        let text = "sequenceDiagram\nA->>B: hi\n%% ask Kim; later\nlink A: Site @ https://example.com\nB->>A: ho"
        let diagram = try #require(SequenceDiagram(text))
        #expect(diagram.text.contains("%% ask Kim; later") && diagram.text.contains("link A: Site"))
        #expect(diagram.items().count == 1 + 2 * 2 + 2, "a frame, two boxes with lines, and two arrows")
    }

    @Test func whatIsWrongIsSaidWithItsLine() {
        #expect(
            problems("sequenceDiagram\nA->>B: hi\nfoo bar").first?.hasPrefix("Line 3: “foo bar” makes no sense") == true
        )
        #expect(
            problems("sequenceDiagram\n\nloop often\nA->>B: hi").first?.hasPrefix("Line 3: This “loop” is not") == true)
        #expect(
            problems("sequenceDiagram\nA->>B: hi\nend") == ["Line 3: There is nothing here for this “end” to close."])
        #expect(problems("sequenceDiagram\nloop x\nelse y\nend") == ["Line 3: “else” only goes inside “alt”."])
        #expect(problems("sequenceDiagram\nA->>: hi").first?.contains("goes to") == true)
        #expect(problems("sequenceDiagram\n->>B: hi").first?.contains("comes from") == true)
        #expect(problems("sequenceDiagram\nNote A: hi").first?.contains("Say where the note goes") == true)
        #expect(problems("sequenceDiagram\nautonumber ten").first?.contains("autonumber") == true)
        // The rest is read all the same.
        #expect(SequenceDiagram.reading("A->>B: hi\nfoo\nB->>A: ho").diagram.steps.count == 2)
    }

    @Test func whatIsLeftOutIsSaidButStopsNothing() {
        let text =
            "sequenceDiagram\nbox Purple Us\nparticipant A\nend\ncreate participant B\n"
            + "A->>B: hi\ndestroy B\ndeactivate A"
        let (diagram, problems) = SequenceDiagram.reading(text)
        #expect(problems.count == 4 && problems.allSatisfy { !$0.isError })
        #expect(diagram.participants.map(\.id) == ["A", "B"] && diagram.isSound)
    }

    @Test func otherTextIsNoSequenceDiagram() {
        for text in ["", "hello", "sequenceDiagram", "graph TD\nA-->B", "A->>B: hi", "a sequenceDiagram\nA->>B: x"] {
            #expect(SequenceDiagram(text) == nil, "\(text)")
        }
        #expect(SequenceDiagram("---\ntitle: Hi\n---\n%% x\nsequenceDiagram;A->>B: x;B->>A: y")?.title == "Hi")
        #expect(SequenceDiagram("sequenceDiagram; A->>B: x; B->>A: y")?.steps.count == 2, "all on one line")
        #expect(MermaidFlowchart(SequenceFixture.login) == nil)
    }

    @Test func hugeTextsAreReadInTimeAndCutOff() {
        let many = "sequenceDiagram\n" + (0..<5_000).map { "P\($0 % 90)->>P\($0 % 7): \($0)" }.joined(separator: "\n")
        let (diagram, problems) = SequenceDiagram.reading(many)
        #expect(diagram.steps.count == SequenceDiagram.stepLimit && !problems.isEmpty)
        #expect(diagram.participants.count == SequenceDiagram.participantLimit)
        #expect(SequenceDiagram(String(repeating: "sequenceDiagram\n", count: 20_000)) == nil)
    }
}

struct SequenceEditingTests {
    private func diagram(_ lines: String) throws -> SequenceDiagram {
        try #require(SequenceDiagram("sequenceDiagram\nparticipant A\nparticipant B\n" + lines))
    }

    /// The steps in short: the words, or what they are.
    private func short(_ diagram: SequenceDiagram) -> String {
        diagram.steps.map { step in
            switch step.kind {
            case .message(let message): message.words
            case .open: "("
            case .branch: "|"
            case .close: ")"
            default: "?"
            }
        }
        .joined()
    }

    @Test func namesInARowAreAddedAtOnceAndOnlyOnce() {
        var diagram = SequenceDiagram()
        let added = diagram.addParticipants("Web App, Server,, server ,End\nUser")
        #expect(added == ["WebApp", "Server", "PEnd", "User"])
        #expect(diagram.participants.map(\.isActor) == [false, false, false, true])
        diagram.addParticipants("数据库")
        #expect(diagram.participants.last?.id == "P")
        #expect(SequenceDiagram.reading(diagram.text).diagram == diagram)
    }

    @Test func aBlockMovesWholeAndNeverBreaks() throws {
        var made = try diagram("A->>B: 1\nalt x\nA->>B: 2\nelse y\nA->>B: 3\nend\nA->>B: 4")
        #expect(short(made) == "1(2|3)4")
        let (open, branch, end) = (made.steps[1].id, made.steps[3].id, made.steps[5].id)
        #expect(made.depths == [0, 0, 1, 0, 1, 0, 0])
        made.move(open, earlier: true)
        #expect(short(made) == "(2|3)14")
        made.move(open, earlier: false)
        #expect(short(made) == "1(2|3)4")
        made.move(end, earlier: false)
        #expect(short(made) == "1(2|34)", "its end takes in one more")
        // Neither goes before the beginning, nor a block into itself.
        let moves = [made.move(branch, to: 0), made.move(end, to: 1), made.move(open, to: 3)]
        #expect(moves == [false, false, false] && short(made) == "1(2|34)")
        made.move(made.steps[0].id, to: 3)
        #expect(short(made) == "(21|34)")
        made.remove(open)
        #expect(short(made) == "2134")
    }

    @Test func aStepIsWrappedAndPeopleLeaveWithWhatTheySaid() throws {
        var made = try diagram("A->>B: 1\nB->>C: 2")
        let opener = made.wrap(made.steps[0].id, in: .loop)
        #expect(short(made) == "(1)2" && made.steps[0].id == opener)
        #expect(made.stepCount(of: "C") == 1)
        made.removeParticipant("C")
        #expect(short(made) == "(1)" && made.participants.count == 2)
        made.moveParticipant("A", by: 1)
        #expect(made.participants.map(\.id) == ["B", "A"])
    }

    @Test func stepsKeepTheirIdentityWhileTheTextIsTyped() throws {
        let old = try diagram("A->>B: 1\nA->>B: 2\nA->>B: 3\nNote over A: 4")
        func adopted(_ lines: String) throws -> [Int?] {
            var next = try diagram(lines)
            next.adoptSteps(of: old)
            return next.steps.map { old.place(of: $0.id) }
        }
        #expect(try adopted("A->>B: 1\nB->>A: 2b\nA->>B: 3\nNote over A: 4") == [0, 1, 2, 3])
        #expect(try adopted("A->>B: 1\nA->>B: 3\nNote over A: 4") == [0, 2, 3])
        #expect(try adopted("A->>B: 3\nA->>B: 1\nA->>B: 2\nNote over A: 4") == [2, 0, 1, 3])
        #expect(try adopted("A->>B: 1\nA->>B: 2\nloop x\nA->>B: 3\nend\nNote over A: 4") == [0, 1, nil, 2, nil, 3])
    }
}
