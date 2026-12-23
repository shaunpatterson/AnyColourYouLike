import Foundation
import Testing

@testable import AnyColourCore

/// Keeps what the model was asked.
private actor Asked {
    var inputs: [String] = []
    func add(_ input: String) { inputs.append(input) }
}

private struct FakeModel: AssistantModel {
    var unavailableReason: String?
    var ideas: [String] = []
    var outline = AssistantOutline(topic: "", branches: [])
    var points: [String] = []
    var found: [AssistantTask] = []
    var rewritten: @Sendable (String) -> String = \.self
    let asked = Asked()

    func brainstorm(_ topic: String) async -> [String] {
        await asked.add(topic)
        return ideas
    }

    func mindMap(_ topic: String) async -> AssistantOutline {
        await asked.add(topic)
        return outline
    }

    func summarise(_ text: String) async -> [String] {
        await asked.add(text)
        return points
    }

    func tasks(from notes: String) async -> [AssistantTask] {
        await asked.add(notes)
        return found
    }

    func rewrite(_ text: String, _: RewriteStyle) async -> String {
        await asked.add(text)
        return rewritten(text)
    }
}

private func note(_ text: String) -> Item {
    Item(content: .sticky(Sticky(frame: Rect(x: 0, y: 0, width: 100, height: 100), text: text)))
}

/// Pairs of boxed items that cover each other.
private func overlaps(_ board: Board) -> Int {
    let boxes = board.items.filter { if case .connector = $0.content { false } else { true } }.map(\.bounds)
    return boxes.indices.reduce(0) { total, i in
        total + boxes.dropFirst(i + 1).count { boxes[i].insetBy(0.5).intersects($0) }
    }
}

struct AssistantAnswerTests {
    @Test func ideasLoseListMarkersQuotesRepeatsAndNoise() async throws {
        let model = FakeModel(ideas: [
            "1. Bake sale", "- **Raffle**", "  \"Fun run\"  ", "bake sale", "---", "", "{}", "3.5 km walk",
            "* [ ] Quiz\nnight", String(repeating: "x", count: 500),
        ])
        let ideas = try await Assistant(model: model).ideas(about: "  Fundraising ")
        #expect(Array(ideas.prefix(5)) == ["Bake sale", "Raffle", "Fun run", "3.5 km walk", "Quiz night"])
        #expect(ideas.last?.count == 120)
        #expect(await model.asked.inputs == ["Fundraising"])
    }

    @Test func emptyOrGarbageAnswersAreReportedNotUsed() async {
        let model = FakeModel(
            ideas: ["", "..."], outline: .init(topic: "T", branches: [.init(title: "--", points: ["a"])]),
            points: ["•"], found: [AssistantTask(task: " ")]
        ) { _ in "  \n " }
        let assistant = Assistant(model: model)
        let useless = AssistantError.nothingUseful
        await #expect(throws: useless) { try await assistant.ideas(about: "x") }
        await #expect(throws: useless) { try await assistant.outline(about: "x") }
        await #expect(throws: useless) { try await assistant.summary(of: ["x"]) }
        await #expect(throws: useless) { try await assistant.tasks(from: ["x"]) }
        await #expect(throws: useless) { try await assistant.rewrite([note("x")], .shorter) }
    }

    @Test func nothingIsAskedWithoutInputOrAModel() async {
        let model = FakeModel(ideas: ["a"])
        let assistant = Assistant(model: model)
        let empty = AssistantError.nothingToWorkWith
        await #expect(throws: empty) { try await assistant.ideas(about: "  ") }
        await #expect(throws: empty) { try await assistant.outline(about: "!?") }
        await #expect(throws: empty) { try await assistant.summary(of: []) }
        await #expect(throws: empty) { try await assistant.tasks(from: ["🎉"]) }
        await #expect(throws: empty) { try await assistant.rewrite([note("🎉")], .proofread) }

        let off = Assistant(model: FakeModel(unavailableReason: "Switched off."))
        let error = AssistantError.unavailable("Switched off.")
        await #expect(throws: error) { try await off.ideas(about: "x") }
        await #expect(throws: error) { try await off.summary(of: ["x"]) }
        await #expect(throws: error) { try await off.tasks(from: ["x"]) }
        await #expect(throws: error) { try await off.rewrite([note("x")], .shorter) }
        #expect(error.localizedDescription == "Switched off.")
        #expect(await model.asked.inputs.isEmpty)
    }

    @Test func outlineIsTrimmedToSizeAndKeepsTheUsersTopic() async throws {
        let branches = (1...9).map { AssistantOutline.Branch(title: "Theme \($0)", points: ["p", "p", "q"]) }
        let model = FakeModel(outline: .init(topic: "", branches: branches + [.init(title: "theme 1")]))
        let outline = try await Assistant(model: model).outline(about: "Gardens")
        #expect(outline.topic == "Gardens")
        #expect(outline.branches.count == 6 && outline.branches.first?.points == ["p", "q"])
    }

    @Test func aBoardTooBigForTheModelIsSummarisedInPieces() async throws {
        let model = FakeModel(points: ["The gist"])
        let notes = (1...100).map { "Note \($0) " + String(repeating: "word ", count: 30) }
        let huge = String(repeating: "unbroken", count: 1_000)
        let points = try await Assistant(model: model).summary(of: notes + [huge])
        #expect(points == ["The gist"])
        let inputs = await model.asked.inputs
        #expect(inputs.count > 2)
        #expect(inputs.allSatisfy { $0.count <= Assistant.inputLimit })
        let seen = inputs.joined()
        #expect((1...100).allSatisfy { seen.contains("Note \($0) ") }, "no note is dropped")
    }

    @Test func ownersAndDatesTheNotesDoNotContainAreDropped() async throws {
        let model = FakeModel(found: [
            AssistantTask(task: "Book the hall", owner: "Priya", due: "Friday"),
            AssistantTask(task: "Order food", owner: "Sam", due: "none"),
            AssistantTask(task: "book the hall"),
        ])
        let tasks = try await Assistant(model: model).tasks(from: ["priya books the hall by Friday", "food"])
        #expect(
            tasks == [
                AssistantTask(task: "Book the hall", owner: "Priya", due: "Friday"),
                AssistantTask(task: "Order food"),
            ])
    }

    @Test func rewriteListsOnlyRealChanges() async throws {
        let items = [note("teh cat"), note("fine"), note("short"), note("\"quoted\"")]
        let model = FakeModel { text in
            switch text {
            case "teh cat": "\"the cat\""
            case "short": String(repeating: "runaway ", count: 100)
            default: text
            }
        }
        let rewrites = try await Assistant(model: model).rewrite(items, .proofread)
        #expect(rewrites == [.init(id: items[0].id, old: "teh cat", new: "the cat")])
    }

    @Test func longTextIsRewrittenInPiecesAndJoined() async throws {
        let line = String(repeating: "hello ", count: 300)
        let model = FakeModel { $0.uppercased() }
        let rewrites = try await Assistant(model: model).rewrite(
            [note([line, line].joined(separator: "\n"))], .shorter)
        #expect(await model.asked.inputs.count == 2)
        let expected = line.trimmingCharacters(in: .whitespaces).uppercased()
        #expect(rewrites.first?.new == [expected, expected].joined(separator: "\n"))
    }
}

struct AssistantLayoutTests {
    private let centre = Point(x: 50, y: 50)

    private func board() -> Editor { Editor(board: Board(title: "B", items: [note("already here")])) }

    /// One undo removes exactly what was added, and redo brings it back.
    private func expectOneStep(_ editor: Editor, added: Int) {
        #expect(editor.board.items.count == 1 + added)
        #expect(editor.selection.count == added)
        #expect(overlaps(editor.board) == 0)
        let after = editor.board
        editor.undo()
        #expect(editor.board.items.count == 1 && !editor.canUndo)
        editor.redo()
        #expect(editor.board == after)
    }

    @Test(arguments: [1, 2, 5, 12, 16])
    func stickiesMakeAGridClearOfEverything(count: Int) throws {
        let editor = board()
        let area = try #require(editor.addStickies((1...count).map { "Idea \($0)" }, centredOn: centre))
        #expect(editor.selectedItems.allSatisfy { area.insetBy(-0.5).contains($0.bounds.center) })
        #expect(editor.assistantNotes.map(\.text) == (1...count).map { "Idea \($0)" }, "read in the order given")
        expectOneStep(editor, added: count)
    }

    @Test func theUsersStickyLookIsUsed() {
        var styles = InsertStyles()
        styles.remember(.sticky(Sticky(frame: Rect(x: 0, y: 0, width: 1, height: 1), color: .green)))
        let editor = board()
        editor.addStickies(["a"], centredOn: centre, styles: styles)
        guard case .sticky(let sticky) = editor.selectedItems.first?.content else { return }
        #expect(sticky.color == .green && sticky.text == "a")
    }

    @Test func mindMapIsATidyTreeThatFurtherEditingUnderstands() throws {
        let editor = board()
        let branches = (1...4).map { b in
            AssistantOutline.Branch(title: "Theme \(b)", points: (1...b).map { "Point \(b).\($0)" })
        }
        editor.addMindMap(AssistantOutline(topic: "Topic", branches: branches), centredOn: centre)
        // 1 root, 4 themes, 10 points and a line to each but the root.
        expectOneStep(editor, added: 29)
        let root = try #require(editor.board.items.first { $0.text == "Topic" })
        let theme = try #require(editor.board.items.first { $0.text == "Theme 1" })
        let point = try #require(editor.board.items.first { $0.text == "Point 1.1" })
        #expect(root.bounds.maxX < theme.bounds.minX && theme.bounds.maxX < point.bounds.minX)
        // The lines are attached, so the board's own mind map commands see the tree.
        let sibling = try #require(editor.addMindMapSibling(of: theme.id))
        #expect(editor.item(sibling) != nil)
    }

    @Test func summaryIsOneBulletedNoteTallEnoughForItsText() throws {
        let editor = board()
        let points = Array(repeating: String(repeating: "long point ", count: 12), count: 6)
        let area = try #require(editor.addSummary(points, centredOn: centre))
        #expect(area.height > 400)
        guard case .sticky(let sticky) = editor.selectedItems.first?.content else { return }
        #expect(sticky.textStyle.list == .bullet && sticky.text == points.joined(separator: "\n"))
        expectOneStep(editor, added: 1)
    }

    @Test func taskTableHasAHeadingAndARowPerTask() {
        let editor = board()
        editor.addTaskTable(
            [AssistantTask(task: "Book hall", owner: "Priya"), AssistantTask(task: "Eat", due: "Fri")],
            centredOn: centre)
        guard case .table(let table) = editor.selectedItems.first?.content else { return }
        #expect(table.cells == ["Task", "Owner", "Due", "Book hall", "Priya", "", "Eat", "", "Fri"])
        expectOneStep(editor, added: 1)
    }

    @Test func noAnswerAddsNothing() {
        let editor = board()
        #expect(editor.addStickies([], centredOn: centre) == nil)
        #expect(editor.addSummary([], centredOn: centre) == nil)
        #expect(editor.addTaskTable([], centredOn: centre) == nil)
        #expect(!editor.canUndo)
    }

    @Test func rewritesAreOneStepAndNeverOverwriteNewerText() {
        var locked = note("locked")
        locked.locked = true
        let items = [note("one"), note("two"), note("edited since"), locked]
        let editor = Editor(board: Board(title: "B", items: items))
        let rewrites = zip(items, ["one", "two", "original", "locked"]).map { item, old in
            Assistant.Rewrite(id: item.id, old: old, new: old + "!")
        }
        let gone = Assistant.Rewrite(id: UUID(), old: "x", new: "y")
        #expect(editor.apply(rewrites + [gone]))
        #expect(editor.board.items.map(\.text) == ["one!", "two!", "edited since", "locked"])
        editor.undo()
        #expect(editor.board.items.map(\.text) == ["one", "two", "edited since", "locked"] && !editor.canUndo)
        #expect(!editor.apply([gone]))
    }

    @Test func anOpenDragIsNotMergedWithTheAnswer() {
        let editor = board()
        editor.beginTransaction()
        editor.rename("Dragging")
        editor.addStickies(["a"], centredOn: centre)
        editor.undo()
        #expect(editor.board.items.count == 1 && editor.board.title == "Dragging")
    }

    @Test func textIsReadTopToBottomSkippingInkAndHiddenLayers() {
        func text(_ value: String, x: Double, y: Double) -> Item {
            Item(content: .text(TextBox(frame: Rect(x: x, y: y, width: 10, height: 10), text: value)))
        }
        var secret = text("secret", x: 0, y: 0)
        let layer = Layer(name: "L", hidden: true)
        secret.meta.layer = layer.id
        let items = [text("third", x: 0, y: 100), text("second", x: 100, y: 0), text("first", x: 0, y: 0), secret]
        let editor = Editor(board: Board(title: "B", items: items, layers: [layer]))
        #expect(editor.assistantBoardTexts == ["first", "second", "third"])
    }
}
