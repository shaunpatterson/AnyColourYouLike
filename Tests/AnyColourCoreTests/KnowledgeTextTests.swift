import Testing

@testable import AnyColourCore

@Suite struct KnowledgeTextTests {
    /// Every fact as "from label to kind", with arrowheads.
    private func facts(_ text: String) -> [String] {
        let read = KnowledgeText(text)
        #expect(read.problems.isEmpty, "\(text)")
        return read.facts.map { fact in
            let (from, to) = (read.nodes[fact.from].name.words, read.nodes[fact.to].name.words)
            let heads = (fact.backArrow ? "<" : "") + (fact.arrow ? ">" : "")
            return [from, fact.label, to, fact.kind.rawValue + heads].filter { !$0.isEmpty }.joined(separator: " | ")
        }
    }

    @Test(arguments: [
        "A -> B", "A --> B", "A → B", "A->B", "A —> B", "A –> B", "- A -> B", "B <- A", "A ----> B", "B ← A",
    ])
    func anArrowMayBeWrittenInManyWays(text: String) { #expect(facts(text) == ["A | B | solid>"]) }

    @Test(arguments: [
        "A -R4-> B", "A - R4 -> B", "A --R4--> B", "A -- R4 --> B", "A -->|R4| B", "A —R4→ B", "A, R4, B", "A\tR4\tB",
        "A;R4;B", "B <-R4- A", "\"A\",\"R4\",\"B\"", "A -\"R4\"-> B",
    ])
    func aLabelGoesInTheArrowOrBetweenCommas(text: String) { #expect(facts(text) == ["A | R4 | B | solid>"]) }

    @Test func whatALineLooksLikeIsHowItIsTyped() {
        #expect(facts("Entity -- Relationship -- Item") == ["Entity | Relationship | Item | dashed"])
        #expect(facts("A -- B") == ["A | B | dashed"] && facts("A — B") == ["A | B | dashed"])
        #expect(facts("A - B") == ["A | B | solid"] && facts("A --- B") == ["A | B | solid"])
        #expect(facts("A ..> B") == ["A | B | dashed>"] && facts("A -.-> B") == ["A | B | dashed>"])
        #expect(facts("A => B") == ["A | B | strong>"] && facts("A ==R3==> B") == ["A | R3 | B | strong>"])
        #expect(facts("A ~R5~> B") == ["A | R5 | B | accent>"] && facts("A <-> B") == ["A | B | solid<>"])
    }

    @Test func severalNamesAndArrowsOnALineAreSeveralFacts() {
        #expect(facts("A -> B, C") == ["A | B | solid>", "A | C | solid>"])
        #expect(facts("A, B -> C -x-> D") == ["A | C | solid>", "B | C | solid>", "C | x | D | solid>"])
    }

    @Test func dashesAndMarksInWordsAreWords() {
        #expect(facts("Smith-Jones -> e-mail") == ["Smith-Jones | e-mail | solid>"])
        #expect(facts("E = mc2 -> Einstein") == ["E = mc2 | Einstein | solid>"])
        #expect(facts("Wait... -> C#") == ["Wait... | C# | solid>"])
        #expect(facts("1990–2000 -> 3.5%") == ["1990–2000 | 3.5% | solid>"])
        #expect(facts("\"A -> B, or C#1\" -> \"She said \"\"no\"\"\"") == ["A -> B, or C#1 | She said \"no\" | solid>"])
        #expect(KnowledgeText("Meet at 10:30").nodes.map(\.name.words) == ["Meet at 10:30"])
    }

    @Test func sameWordsAreTheSameNodeUnlessTheyHaveANumber() {
        let read = KnowledgeText("Chunk -> Entity\nchunk  -> Entity#1\nChunk#1 -> Entity#1")
        #expect(read.nodes.map(\.name.words) == ["Chunk", "Entity", "Entity", "Chunk"])
        #expect(read.facts.map(\.to) == [1, 2, 2])
    }

    @Test func aKindGoesForAllWithTheSameWordsButForThoseWithTheirOwn() {
        let read = KnowledgeText("Main: Record\nRecord#1 -> Record#2, Chunk\nfaded: Record#2, Lonely")
        #expect(read.nodes.map(\.name.words) == ["Record", "Record", "Chunk", "Lonely"])
        #expect(read.nodes.map(\.kind) == [.main, .faded, nil, .faded])
        // The start of a fact can say it too.
        #expect(KnowledgeText("Main: A -> B").nodes.map(\.kind) == [.main, nil])
    }

    @Test func aTableMayHaveHeadings() {
        #expect(
            facts("Subject,Relation,Object\nAnn,knows,Ben\nBen,,Cy") == [
                "Ann | knows | Ben | solid>", "Ben | Cy | solid>",
            ])
    }

    private static let mistakes: [(String, String)] = [
        ("A -> ", "There is no name after the arrow."), ("-> B", "There is no name before the arrow."),
        ("A -> A", "“A” cannot lead to itself. For two alike, write A#1 and A#2."),
        ("Ann, Ben", "Write three parts, such as Ann, knows, Ben, or an arrow between two names."),
        ("a, b, c, d", "Write three parts, such as Ann, knows, Ben, or an arrow between two names."),
        ("Main:", "Say which names are main, such as Main: Record."),
        ("Big: Record", "“Big” is not a kind. The kinds are main, item, detail and faded."),
        ("\"Ann -> Ben", "There is no quotation mark to end the name."),
        (", b, c", "The first of the three parts is empty."), ("a\tb\t", "The last of the three parts is empty."),
    ]

    @Test(arguments: mistakes)
    func whatMakesNoSenseIsSaidWithItsLineAndTheRestIsKept(line: String, message: String) {
        let read = KnowledgeText("Record -> Chunk\n\n\(line)\nChunk -> Entity")
        #expect(read.problems.map(\.line) == [3] && read.facts.count == 2)
        #expect(read.problems.first?.message.hasPrefix(message) == true, "\(read.problems)")
    }

    @Test func aHugeListStopsWithAReason() {
        let read = KnowledgeText((0..<3_000).map { "a\($0) -> b\($0)" }.joined(separator: "\n"))
        #expect(read.nodes.count <= KnowledgeText.nodeLimit + 1 && read.problems.count == 1)
    }

    @Test(arguments: [KnowledgeFixture.records, KnowledgeFixture.relations])
    func whatIsWrittenBackIsWhatWasTyped(text: String) {
        func lines(_ text: String) -> Set<[String]> {
            Set(
                text.split(separator: "\n").map {
                    $0.split { " ,".contains($0) }.map(String.init).sorted()
                })
        }
        let read = KnowledgeText(text)
        #expect(read.problems.isEmpty && lines(read.written) == lines(text), "\(read.written)")
    }

    @Test func oddNamesAreWrittenInQuotes() {
        let odd = ["a -> b", "a, b", "C#1", "- x", "Main: y", "say \"hi\"", "", "a|b"]
        let names = odd.map { KnowledgeText.Node(name: KnowledgeText.Name($0, $0.isEmpty ? "1" : nil)) }
        let facts = (1..<odd.count).map { KnowledgeText.Fact(from: 0, to: $0, label: "is -> #\($0)", kind: .accent) }
        let text = KnowledgeText(nodes: names, facts: facts)
        let read = KnowledgeText(text.written)
        #expect(read == text, "\(text.written)")
    }

    @Test func whatASpreadsheetWritesIsReadCellByCell() {
        #expect(facts("Ann\tknows\tBen\t\t ") == ["Ann | knows | Ben | solid>"], "empty cells at the end are nothing")
        #expect(facts("\"Ann; Ben\";know;Cy") == ["Ann; Ben | know | Cy | solid>"])
    }

    @Test func quotesWithinANameAndUnusualNumbersAreRead() {
        #expect(facts("\"Ann\" \"Annie\" -> Ben") == ["Ann “Annie” | Ben | solid>"])
        #expect(facts("Chunk#old_1 -> Chunk") == ["Chunk | Chunk | solid>"])
    }

    @Test func aWordWithAColonIsANameWhenNoKindWasMeant() {
        let read = KnowledgeText("Record -> Chunk\nProject: Alpha")
        #expect(read.nodes.map(\.name.words) == ["Record", "Chunk", "Project: Alpha"] && read.problems.isEmpty)
    }

    @Test func problemsAreToldInTheOrderOfTheLines() {
        let read = KnowledgeText("Big: Record\nChunk ->\nRecord -> Chunk")
        #expect(read.problems.map(\.line) == [1, 2])
    }

    @Test func whatIsTooMuchIsSaidWithTheLastLineThatFits() {
        for (line, count) in [(0, KnowledgeText.nodeLimit / 2), (1, KnowledgeText.factLimit)] {
            let lines = (0...count).map { line == 0 ? "a\($0) -> b\($0)" : "A -> B" }
            let read = KnowledgeText(lines.joined(separator: "\n"))
            #expect(read.facts.count == count && read.problems.map(\.line) == [count + 1])
            #expect(read.problems.first?.message.contains("after line \(count).") == true)
        }
    }

    @Test(arguments: [
        "Lonely", "Main: Hub#1", "Main: Record\nRecord#1 -> Record#2", "A -> B\nLonely",
        "Main: Record#1\nItem: Record#2\nRecord#1 -> Record#2", "Main: Record, Hub\nA -> B\nRecord#1\nRecord#2",
    ])
    func kindsAndLoneNamesAreWrittenOnce(text: String) { #expect(KnowledgeText(text).written == text) }
}
