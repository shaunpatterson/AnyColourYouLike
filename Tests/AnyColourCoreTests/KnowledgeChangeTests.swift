import Foundation
import Testing

@testable import AnyColourCore

/// Changing the text of a map that is on the board: what is what, and what stays as it was.
@Suite struct KnowledgeChangeTests {
    private let c = CanvasController(editor: Editor(board: Board(title: "b")))
    private var items: [Item] { c.editor.board.items }

    /// Puts the text on the board, or in the place of the text of the map that is there.
    private func write(_ text: String, _ theme: MapTheme? = nil) throws {
        if items.isEmpty { c.askForMap() } else { c.askForMapText() }
        let request = try #require(c.mapRequest)
        c.mapRequest = nil
        c.answer(request, with: KnowledgeText(text), theme: theme, biggerHubs: false, in: nil)
    }

    private func node(_ words: String) throws -> Item {
        try #require(items.first { !$0.isConnector && $0.text == words })
    }

    private func onlyLine() throws -> (id: UUID, look: Connector) {
        let lines = items.filter(\.isConnector)
        guard lines.count == 1, case .connector(let line) = lines[0].content else {
            throw CocoaError(.featureUnsupported)
        }
        return (lines[0].id, line)
    }

    private func color(_ id: UUID) {
        c.editor.selection = [id]
        c.editor.setColor(.purple)
        c.editor.selection = []
    }

    // MARK: Names

    @Test(arguments: [
        ("Lone\nA -> B", "Alone\nA -> B", "Lone", "Alone"), ("A -> B", "Ann -> Bea", "B", "Bea"),
        ("Record -> Chunk", "New\nRecord -> Part", "Chunk", "Part"),
        ("Lone\nA -> B", "New\nLone#1\nOther\nA -> B", "Lone", "Lone"),
        ("A -> B\nC -> D", "D -> E\nB -> A\nC -> D", "D", "D"),
    ])
    func aNodeWithNewWordsIsStillTheSameOne(before: String, after: String, old: String, new: String) throws {
        try write(before)
        let id = try node(old).id
        try write(after)
        #expect(c.editor.item(id)?.text == new)
    }

    @Test func nodesWithTheSameWordsAreToldApartByTheirNumbers() throws {
        try write("Record#1 -> Ann\nRecord#2 -> Ben")
        let before = Set(items.map(\.id))
        c.askForMapText()
        let text = try #require(c.mapRequest).draft.text
        #expect(Set(text.nodes.compactMap(\.name.tag)) == ["1", "2"])
        try write(text.written.split(separator: "\n").reversed().joined(separator: "\n"))
        #expect(Set(items.map(\.id)) == before, "no line had to be drawn anew")
    }

    @Test func aNewNameLeavesTheLinesAlone() throws {
        try write("A -> B\nA -> C")
        let (a, b, longer) = (try node("A"), try node("B"), try node("C"))
        c.editor.selection = [b.id]
        c.editor.move(by: a.frame.center - b.frame.center + longer.frame.center - a.frame.center)
        c.editor.selection = [longer.id]
        c.editor.move(by: longer.frame.center - a.frame.center)
        let before = items.filter(\.isConnector)
        try write("A -> Bo\nA -> C")
        #expect(items.filter(\.isConnector) == before)
    }

    @Test func aLongerNameMakesItsCircleLarger() throws {
        try write("A -> B")
        let old = try node("B").frame
        try write("A -> Responsibilities of the department")
        let new = try node("Responsibilities of the department").frame
        #expect(new.width > old.width + 9 && new.height == new.width)
        #expect(abs(new.midX - old.midX) < 0.01 && abs(new.midY - old.midY) < 0.01)
    }

    @Test func aNewNodeGoesNearTheMapAndOnNothing() throws {
        try write("A -> B")
        c.editor.selectAll()
        c.editor.move(by: Point(x: 9_000, y: 5_000))
        let old = try [node("A"), node("B")]
        try write("A -> B\nB -> C\nC -> D")
        let new = try [node("C"), node("D")]
        #expect(try old == [node("A"), node("B")])
        for (i, item) in new.enumerated() {
            #expect(!(old + new[..<i]).contains { $0.bounds.isWithin(10, of: item.bounds) })
            #expect(item.frame.center.distance(to: old[1].frame.center) < 900)
        }
        #expect(c.editor.selection == Set((old + new).map(\.id)), "ready to be moved together")
    }

    // MARK: Lines

    @Test(arguments: [("A -has-> B", "has"), ("A -> B", nil)])
    func aLineWithOtherWordsKeepsItsLooks(text: String, label: String?) throws {
        try write("A -had-> B")
        let id = try onlyLine().id
        color(id)
        try write(text)
        let now = try onlyLine()
        #expect(now.id == id && now.look.label == label && now.look.color == .purple && now.look.end.arrow)
    }

    @Test func arrowsAndKindsOfALineChangeInPlace() throws {
        try write("A -> B")
        let id = try onlyLine().id
        try write("A <-> B")
        #expect(try onlyLine().look.start.arrow && onlyLine().look.end.arrow)
        try write("A - B")
        #expect(try !onlyLine().look.start.arrow && !onlyLine().look.end.arrow)
        try write("A -> B")
        #expect(try !onlyLine().look.start.arrow && onlyLine().look.end.arrow)
        try write("A => B")
        #expect(try onlyLine().look.lineWidth == MapTheme.earth.line(.strong).width)
        #expect(try onlyLine().id == id)
    }

    @Test func ofTwoLinesTheOneThatStillSaysTheSameStays() throws {
        try write("A -one-> B\nA -two-> B")
        let two = try #require(items.first { $0.isConnector && $0.text == "two" }).id
        try write("A -two-> B")
        #expect(try onlyLine().id == two && onlyLine().look.label == "two")
    }

    // MARK: Looks

    @Test func aNewThemeIsForAllAndTheOldOneChangesNothing() throws {
        try write("A -> B", .earth)
        let a = try node("A").id
        color(a)
        let before = try node("A")
        try write("A -had-> B", .earth)
        #expect(c.editor.item(a) == before, "its color was chosen by hand")
        try write("A -had-> B", .candy)
        #expect(items.allSatisfy { $0.meta.mapPart?.theme == "candy" } && c.editor.item(a) != before)
    }

    @Test func aNewMapIsInTheMiddleOfTheViewOnTheLayerInUse() throws {
        let layer = Layer(name: "Mine")
        c.editor.change { $0.layers = [Layer(name: "Base"), layer] }
        c.editor.activeLayer = layer.id
        c.tool = .hand
        c.askForMap()
        let view = Rect(x: 3_000, y: 2_000, width: 800, height: 600)
        c.answer(
            try #require(c.mapRequest), with: KnowledgeText("A -> B"), theme: .earth, biggerHubs: false, in: view)
        let area = try #require(c.editor.knowledgeMap.area)
        #expect(area.center.distance(to: view.center) < 0.01)
        #expect(items.allSatisfy { $0.meta.layer == layer.id })
        #expect(c.tool == .select, "it can be moved at once")
    }

    @Test func askingForTheTextEndsTyping() throws {
        try write("A -> B")
        let a = try node("A").id
        for ask in [c.askForMap, c.askForMapText] {
            c.editingItem = a
            ask()
            #expect(c.editingItem == nil && c.mapRequest != nil)
            c.mapRequest = nil
        }
    }
}
