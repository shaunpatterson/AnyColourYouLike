import Foundation
import Testing

@testable import AnyColourCore

struct MermaidTests {
    private func chart(_ text: String) throws -> MermaidFlowchart { try #require(MermaidFlowchart(text)) }

    private func links(_ text: String) throws -> [String] {
        try chart("graph TD\n" + text).edges.map { "\($0.from)>\($0.to)\($0.text.isEmpty ? "" : ":\($0.text)")" }
    }

    @Test func whatAChatbotWritesIsRead() throws {
        let made = try chart(
            """
            ```mermaid
            %%{init: {'theme': 'base'}}%%
            flowchart LR
                A["Start (here)"] --> B{Is it<br/>working?}
                B -->|Yes| C([Done]):::good
                B -- "No, not yet" --> D[(Logs)]; D -.-> A
                classDef good fill:#9f6,stroke:#333,stroke-width:4px
                style D fill:#ffcc00
                click A "https://example.com"
            ```
            """)
        #expect(made.direction == .right)
        #expect(made.nodes.map(\.text) == ["Start (here)", "Is it\nworking?", "Done", "Logs"])
        #expect(made.nodes.map(\.shape) == [.box, .diamond, .stadium, .cylinder])
        #expect(made.edges.map(\.text) == ["", "Yes", "No, not yet", ""])
        #expect(made.edges.map(\.isDotted) == [false, false, false, true])
        #expect(made.nodes[2].fill == RGBA(cssHex: "#99ff66") && made.nodes[3].fill == RGBA(r: 1, g: 0.8, b: 0))
    }

    @Test func chainsAndCrowdsAndEveryKindOfLine() throws {
        #expect(try links("A --> B --> C") == ["A>B", "B>C"])
        #expect(try links("A & B --> C & D") == ["A>C", "A>D", "B>C", "B>D"])
        #expect(try links("A-->B;B---C") == ["A>B", "B>C"])
        #expect(
            try links("A -- one two --> B\nB == three ==> C\nC -. four .-> D") == [
                "A>B:one two", "B>C:three", "C>D:four",
            ])
        #expect(try links("a-b --> c.d-->e") == ["a-b>c.d", "c.d>e"])
        #expect(try links("A ------> B") == ["A>B"])
        let kinds = try chart("graph\nA <--> B\nB --- C\nC ==> D\nD ~~~ E\nE --x F\nF --o G").edges
        #expect(kinds.map(\.startArrow) == [true, false, false, false, false, false])
        #expect(kinds.map(\.endArrow) == [true, false, true, false, true, true])
        #expect(kinds.map(\.isThick) == [false, false, true, false, false, false] && kinds[3].isHidden)
        #expect(kinds.map(\.to) == ["B", "C", "D", "E", "F", "G"])
    }

    @Test func everyKindOfNode() throws {
        let made = try chart(
            #"""
            graph
            a[a] --> b(b) --> c([c]) --> d[[d]] --> e[(e)] --> f((f)) --> g{g} --> h{{h}} --> i[/i/] --> j[\j\]
            k[/k\] --> l[\l/] --> m>m] --> n(((n))) --> o["] --> no"]
            """#)
        #expect(
            made.nodes.map(\.shape) == [
                .box, .rounded, .stadium, .subroutine, .cylinder, .circle, .diamond, .hexagon, .leaning, .leaning,
                .trapezoid, .trapezoid, .flag, .circle, .box,
            ])
        #expect(made.nodes.map(\.text) == "abcdefghijklmn".map(String.init) + ["] --> no"])
    }

    @Test func otherTextIsLeftAlone() {
        for text in [
            "", "graph", "graph paper is nice", "flowchart of the plan", "graph TD", "sequenceDiagram\nA->>B: hi",
            "A --> B", "```\nA --> B\n```", "graph TD\n%% nothing",
        ] { #expect(MermaidFlowchart(text) == nil, "\(text)") }
    }

    @Test func subgraphsBecomeFramesAroundWhatIsInThem() throws {
        let items = try chart(
            """
            flowchart TB
            subgraph Back [Back end]
                direction LR
                api --> db[(Data)]
                subgraph inner
                    cache
                end
            end
            subgraph Two words
                page
            end
            page --> api
            page --> inner
            """
        ).items()
        let frames = items.filter(\.isContainer)
        #expect(frames.map(FrameTitle.text) == ["Back end", "inner", "Two words"])
        func item(_ text: String) throws -> Item { try #require(items.first { $0.text == text }) }
        #expect(try item("api").meta.container == frames[0].id && item("cache").meta.container == frames[1].id)
        #expect(frames[1].meta.container == frames[0].id && frames[2].meta.container == nil)
        for child in items {
            guard let home = frames.first(where: { $0.id == child.meta.container }) else { continue }
            #expect(home.frame.encloses(child.frame), "\(child.text)")
        }
        #expect(!frames[0].frame.intersects(frames[2].frame))
        // A line may end at a frame.
        #expect(items.contains { $0.isConnector && $0.connectsTo(frames[1].id) })
    }

    @Test func arrowsGoOneWayAndNothingOverlaps() throws {
        var random = ShuffleGenerator(state: 9)
        for (name, direction) in [("TD", 0), ("LR", 1), ("BT", 2), ("RL", 3)] {
            // No circles, so that every arrow can go the right way.
            let lines = (0..<60).map { _ in
                let from = Int.random(in: 0..<29, using: &random)
                return "n\(from)[Step \(from)] --> n\(Int.random(in: from + 1..<30, using: &random))"
            }
            let items = try chart("graph \(name)\n" + lines.joined(separator: "\n")).items()
            let boxes = items.filter { !$0.isConnector }
            for (i, a) in boxes.enumerated() {
                #expect(boxes[(i + 1)...].allSatisfy { !$0.frame.intersects(a.frame) })
            }
            for item in items {
                guard case .connector(let line) = item.content,
                    let from = boxes.first(where: { $0.id == line.start.item })?.frame,
                    let to = boxes.first(where: { $0.id == line.end.item })?.frame
                else { continue }
                let gaps = [to.minY - from.maxY, to.minX - from.maxX, from.minY - to.maxY, from.minX - to.maxX]
                #expect(gaps[direction] >= 0, "\(name)")
            }
        }
    }

    @Test func aChartSurvivesTheWayOutAndBack() throws {
        let first = try chart(
            """
            flowchart LR
            subgraph one [The "first" #1]
                a([Begin]) --> b{Ready?}
            end
            b -->|no| a
            b ==> c[(Store)]
            c -.- d[Two<br>lines]
            c <--> e((Loop))
            """)
        let text = try #require(MermaidFlowchart(describing: first.items())).text
        let second = try chart(text)
        #expect(Set(second.nodes.map(\.text)) == Set(first.nodes.map(\.text)))
        func shapes(_ chart: MermaidFlowchart) -> [String: MermaidFlowchart.Node.Shape] {
            Dictionary(uniqueKeysWithValues: chart.nodes.map { ($0.text, $0.shape) })
        }
        #expect(shapes(second) == shapes(first) && second.groups.map(\.title) == ["The \"first\" #1"])
        func edges(_ chart: MermaidFlowchart) -> Set<String> {
            let names = Dictionary(uniqueKeysWithValues: chart.nodes.map { ($0.id, $0.text) })
            return Set(
                chart.edges.map {
                    [
                        names[$0.from] ?? "", names[$0.to] ?? "", $0.text, "\($0.startArrow) \($0.endArrow)",
                        "\($0.isDotted)", "\($0.isThick)",
                    ]
                    .joined(separator: " ")
                })
        }
        #expect(edges(second) == edges(first) && second.direction == .right)
        #expect(MermaidFlowchart(describing: [Item(content: sharedBox(0, "alone"))]) == nil)
    }

    /// Whatever is written on a board, Mermaid's own signs and line breaks of other systems included.
    @Test(arguments: [
        "a | b", "a\r\nb", "a\u{2028}b", "**bold**", "`code`", "C:\\new", "1 <br/> 2", "&lt;b&gt;", "#35; #amp; #quot;",
        "\"", "]\" --> x", "\u{301}accent first", String(repeating: "long ", count: 390),
    ])
    func wordsSurviveTheWayOutAndBack(words: String) throws {
        let (from, to) = (Item(content: sharedBox(0, words)), Item(content: sharedBox(300, "end")))
        var line = Connector(start: .init(item: from.id, point: .zero), end: .init(item: to.id, point: .zero))
        line.label = words
        let sent = try #require(MermaidFlowchart(describing: [from, to, Item(content: .connector(line))]))
        let read = try chart(sent.text)
        let expected = words.replacing("\r\n", with: "\n").replacing("\u{2028}", with: "\n")
        #expect(read.nodes.map(\.text) == [expected, "end"] && read.edges.map(\.text) == [expected])
    }

    @Test func aBracketInQuotesDoesNotEndASlantedNode() throws {
        let made = try chart(
            #"""
            graph
            a[/"x ]"\] --> b[/"]"/] --> c[/path] --> d[/e/]
            """#)
        #expect(made.nodes.map(\.text) == ["x ]", "]", "/path", "e"])
        #expect(made.nodes.map(\.shape) == [.trapezoid, .leaning, .box, .leaning])
    }

    @Test func endlessWordsAreCutShortButNotSpoilt() throws {
        let endless = String(repeating: "long ", count: 500)
        let made = try chart("graph\nA[\"\(endless)\"] --> B")
        #expect(made.nodes[0].text == String(endless.prefix(2_000)) && made.edges.count == 1)
    }

    @Test func aLineToAnEmptySubgraphLeadsSomewhere() throws {
        let items = try chart("graph\nsubgraph Later\nend\nsubgraph Never\nend\nA --> Later").items()
        let frames = items.filter(\.isContainer)
        #expect(frames.map(FrameTitle.text) == ["Later"], "one that nothing leads to has nothing to show")
        let later = try #require(frames.first)
        #expect(items.contains { $0.isConnector && $0.connectsTo(later.id) })
    }

    @Test func aHugeOrBrokenChartTakesNoTimeAndNoHarm() throws {
        let crowd = (0..<3_000).map { "n\($0) --> n\(($0 * 7 + 1) % 3_000)" }.joined(separator: "\n")
        let big = try chart("graph TD\n" + crowd)
        #expect(big.nodes.count == 1_000)
        let clock = ContinuousClock()
        #expect(clock.measure { _ = big.items() } < .seconds(20))
        for text in [
            "graph TD\nA[", "graph TD\nA[\"", "graph TD\nA --", "graph TD\nA -->", "graph TD\nA -->|",
            "graph TD\nend\nend\nA",
            "graph TD\nsubgraph\nA", "graph TD\nstyle", "graph TD\nclass A", "graph TD\nA:::", "graph TD\nA((((((",
            "graph TD\n" + String(repeating: "subgraph x\n", count: 5_000) + "A",
        ] { _ = MermaidFlowchart(text)?.items() }
        #expect(MermaidFlowchart("graph TD\nA" + String(repeating: " ", count: 300_000)) == nil)
    }
}

private extension Item {
    func connectsTo(_ id: UUID) -> Bool {
        if case .connector(let line) = content { line.end.item == id } else { false }
    }
}
