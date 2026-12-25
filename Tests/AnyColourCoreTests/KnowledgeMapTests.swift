import Foundation
import Testing

@testable import AnyColourCore

@Suite struct KnowledgeMapTests {
    /// A board with a map that was typed.
    private func typed(_ text: String, _ theme: MapTheme = .earth) -> CanvasController {
        let c = CanvasController(editor: Editor(board: Board(title: "b")))
        c.askForMap()
        answer(c, text, theme)
        return c
    }

    private func answer(_ c: CanvasController, _ text: String, _ theme: MapTheme? = nil) {
        guard let request = c.mapRequest else {
            Issue.record("nothing was asked")
            return
        }
        c.mapRequest = nil
        c.answer(request, with: KnowledgeText(text), theme: theme, biggerHubs: false, in: nil)
    }

    private func node(_ c: CanvasController, _ words: String) throws -> Item {
        try #require(c.editor.board.items.first { !$0.isConnector && $0.text == words })
    }

    private func lines(_ c: CanvasController) -> [Connector] {
        c.editor.board.items.compactMap { if case .connector(let line) = $0.content { line } else { nil } }
    }

    private func shape(_ item: Item) throws -> Shape {
        guard case .shape(let shape) = item.content else { throw CancellationError() }
        return shape
    }

    private static let pictures = [(KnowledgeFixture.records, [18, 23]), (KnowledgeFixture.relations, [7, 12])]

    @Test(arguments: pictures)
    func thePicturesItWasAskedForWithAreOrdinaryItems(text: String, counts: [Int]) {
        let c = typed(text)
        #expect(c.editor.board.items.count == counts.reduce(0, +) && lines(c).count == counts[1])
        #expect(lines(c).allSatisfy { $0.start.item != nil && $0.end.item != nil })
        let boxes = c.editor.knowledgeMap.nodes.map(\.bounds)
        for (i, box) in boxes.enumerated() { #expect(!boxes[(i + 1)...].contains { $0.isWithin(10, of: box) }) }
        c.editor.undo()
        #expect(c.editor.board.items.isEmpty && !c.editor.canUndo)
    }

    @Test func linesBetweenTheSameTwoLieApart() throws {
        let c = typed("A -one-> B\nB -two-> A\nA -three-> B")
        let middles = lines(c).map(\.middle)
        for (i, middle) in middles.enumerated() {
            #expect(!middles[(i + 1)...].contains { $0.distance(to: middle) < 20 })
        }
        for line in lines(c) {
            let (from, to) = (c.editor.item(line.start.item ?? UUID()), c.editor.item(line.end.item ?? UUID()))
            for (point, item) in [(line.start.point, from), (line.end.point, to)] {
                let box = try #require(item).bounds
                #expect(abs(point.distance(to: box.center) - box.width / 2) < 0.01, "it ends on the circle")
            }
        }
    }

    @Test func theSameTextAlwaysMakesTheSamePicture() {
        let made = (0..<6).map { _ in lines(typed(KnowledgeFixture.relations)).map(\.polyline) }
        #expect(made.allSatisfy { $0 == made[0] })
    }

    @Test func aNewThemeKeepsWhatEverythingIs() throws {
        let c = typed("Main: Record\nRecord => Chunk\nChunk -- Entity\nDetail: Entity")
        let before = c.editor.board
        let kinds = before.items.map(\.meta.mapPart?.kind)
        c.editor.selection = [try node(c, "Record").id]
        c.editor.setMapTheme(.sketch)
        #expect(c.editor.board.items.map(\.meta.mapPart?.kind) == kinds, "one node stands for all that is joined to it")
        #expect(c.editor.board.items.allSatisfy { $0.meta.mapPart?.theme == "sketch" })
        let record = try shape(node(c, "Record"))
        #expect(record.fill == MapTheme.sketch.node(.main).fill && record.frame.width == 144 && record.textStyle.bold)
        #expect(lines(c).map(\.lineWidth).max() == 5 && lines(c).contains { $0.dash == .dashed })
        c.editor.undo()
        #expect(c.editor.board == before)
        // There and back it is what it was.
        c.editor.setMapTheme(.midnight)
        c.editor.setMapTheme(.earth)
        let (now, then) = (c.editor.board.items.map(\.bounds), before.items.map(\.bounds))
        #expect(zip(now, then).allSatisfy { abs($0.midX - $1.midX) < 0.01 && abs($0.width - $1.width) < 0.01 })
    }

    @Test func aNodeMadeLargerStaysLarger() throws {
        let c = typed("A -> B")
        let a = try node(c, "A")
        c.editor.update(a.id) { content in
            guard case .shape(var shape) = content else { return }
            shape.frame = shape.frame.insetBy(-60)
            content = .shape(shape)
        }
        c.editor.setMapTheme(.sketch)
        #expect(try node(c, "A").frame.width == 220)
    }

    @Test func kindsAreSetOnWhatIsSelected() throws {
        let c = typed("A -> B")
        c.editor.selection = [try node(c, "A").id]
        c.editor.setNodeKind(.main)
        #expect(try node(c, "A").frame.width == 160 && node(c, "B").frame.width == 120)
        let line = try #require(c.editor.board.items.isEmpty ? nil : c.editor.board.items[0])
        c.editor.selection = [line.id]
        c.editor.setLineKind(.dashed)
        #expect(lines(c)[0].dash == .dashed && c.editor.item(line.id)?.meta.mapPart?.line == .dashed)
    }

    // MARK: Arrange

    @Test func arrangingKeepsWhatIsLockedAndIsOneStep() {
        let boxes = (0..<6).map { i in
            Item(
                content: .shape(
                    Shape(kind: .rectangle, frame: Rect(x: Double(i) * 9, y: 0, width: 120, height: 60), text: "\(i)")),
                locked: i == 2)
        }
        let links = (1..<6).map { i in
            Item(
                content: .connector(
                    Connector(
                        start: .init(item: boxes[0].id, point: .zero), end: .init(item: boxes[i].id, point: .zero))))
        }
        let editor = Editor(board: Board(title: "", items: links + boxes))
        let before = editor.board
        editor.selectAll()
        editor.arrangeMap()
        let now = editor.board.items.filter { !$0.isConnector }
        #expect(now[2].frame == boxes[2].frame)
        for (i, item) in now.enumerated() {
            #expect(!now[(i + 1)...].contains { $0.bounds.isWithin(10, of: item.bounds) })
        }
        editor.undo()
        #expect(editor.board == before && !editor.canUndo)
    }

    @Test func hubsGrowWhenAsked() throws {
        let c = typed("Hub -> A, B, C, D, E, F")
        c.editor.arrangeMap(biggerHubs: true)
        #expect(try node(c, "Hub").frame.width > 1.3 * node(c, "A").frame.width)
    }

    // MARK: Changing the text

    @Test func theTextComesBackAndUnchangedChangesNothing() {
        let c = typed(KnowledgeFixture.relations, .sketch)
        let before = c.editor.board
        c.editor.selection = [c.editor.board.items.last?.id ?? UUID()]
        c.askForMapText()
        let text = c.mapRequest?.draft.text.written ?? ""
        for line in ["E1 -R1-> E2", "E4 ~R5~> E1", "E3 =R3=> E2"] { #expect(text.contains(line)) }
        answer(c, text)
        #expect(c.editor.board == before)
    }

    @Test func whatIsNewFindsAPlaceAndTheRestStaysWhereItIs() throws {
        let c = typed("Record#1 -> Chunk\nRecord#2 -> Chunk")
        let chunk = try node(c, "Chunk")
        c.editor.update(chunk.id) { content in
            guard case .shape(var shape) = content else { return }
            shape.fill = .purple
            content = .shape(shape)
        }
        let old = c.editor.board
        c.askForMapText()
        let text = try #require(c.mapRequest).draft.text.written
        answer(c, text.replacing("Chunk", with: "Part") + "\nPart -made of-> Entity\nMain: Entity")
        #expect(c.editor.board.items.count == old.items.count + 2)
        for item in old.items where !item.isConnector && item.id != chunk.id { #expect(c.editor.item(item.id) == item) }
        let part = try #require(c.editor.item(chunk.id))
        #expect(try part.text == "Part" && part.frame == chunk.frame && shape(part).fill == .purple)
        #expect(try node(c, "Entity").meta.mapPart?.node == .main)
        c.editor.undo()
        #expect(c.editor.board == old)

        // A name that is no longer mentioned goes, with its line.
        c.editor.selection = []
        c.askForMapText()
        answer(c, "Record#1 -> Chunk")
        #expect(c.editor.board.items.count == 3)
    }

    @Test func whatAnotherPersonMovedMeanwhileStaysThere() throws {
        let c = typed("A -> B")
        c.askForMapText()
        let a = try node(c, "A")
        c.editor.selection = [a.id]
        c.editor.move(by: Point(x: 0, y: 500))
        answer(c, "A -> B\nMain: B")
        #expect(try node(c, "A").frame.y == a.frame.y + 500)
    }

    @Test func aPartFromANewerVersionIsKept() throws {
        let json = #"{"mapPart":{"theme":"neon","kind":"group"},"votes":2}"#
        let meta = try JSONDecoder().decode(ItemMeta.self, from: Data(json.utf8))
        #expect(meta.mapPart?.node == .item && meta.mapPart?.look == .earth && meta.mapPart?.theme == "neon")
        #expect(try JSONDecoder().decode(ItemMeta.self, from: JSONEncoder().encode(meta)) == meta)
        let odd = try JSONDecoder().decode(ItemMeta.self, from: Data(#"{"mapPart":7,"votes":2}"#.utf8))
        #expect(odd.mapPart == nil && odd.votes == 2)
        for share in ["1e300", "\"x\"", "{}"] {
            let bend = try JSONDecoder().decode([LineBend].self, from: Data("[\(share)]".utf8))
            #expect(abs(bend[0].share) <= 1)
        }
    }
}
