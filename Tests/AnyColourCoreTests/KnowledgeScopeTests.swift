import Foundation
import Testing

@testable import AnyColourCore

/// What belongs to a map, and how it is set out.
@Suite struct KnowledgeScopeTests {
    private let editor = Editor(board: Board(title: ""))

    private func node(_ words: String, _ x: Double, _ y: Double, _ kind: NodeKind = .item) -> UUID {
        let item = MapTheme.earth.makeNode(words, kind, at: Point(x: x, y: y), id: UUID())
        editor.change { $0.items.append(item) }
        return item.id
    }

    private func box(_ id: UUID) -> Rect { editor.item(id)?.frame ?? tableBox(0, 0, 0, 0) }

    private func line(_ id: UUID) throws -> Connector {
        guard case .connector(let line) = editor.item(id)?.content else { throw CocoaError(.featureUnsupported) }
        return line
    }

    private func names(_ selection: Set<UUID>) -> [String] {
        editor.selection = selection
        return editor.knowledgeMap.nodes.map(\.text)
    }

    // MARK: What belongs to it

    @Test func oneThingOrALineStandsForAllThatHangsTogether() {
        let (a, b, c) = (node("A", 0, 0), node("B", 300, 0), node("C", 600, 0))
        let (d, e) = (node("D", 0, 900), node("E", 300, 900))
        let first = editor.arrow(a, b)
        editor.arrow(b, c)
        editor.arrow(d, e)
        #expect(names([first]) == ["A", "B", "C"] && names([c]) == ["A", "B", "C"])
        #expect(names([a, b]) == ["A", "B"], "of several only they are meant")
        #expect(editor.knowledgeMap.lines.map(\.id) == [first])
    }

    @Test func aMapEndsAtWhatHasNoName() {
        let (a, b) = (node("A", 0, 0), node("B", 600, 0))
        let picture = editor.insert(.picture(Picture(frame: tableBox(250, 0, 90, 90), asset: "p")))
        editor.arrow(a, picture)
        editor.arrow(picture, b)
        #expect(names([a]) == ["A"] && editor.knowledgeMap.lines.isEmpty)
    }

    @Test func framesPicturesAndWhatIsInATableAreNoNodes() {
        let frame = editor.addFrame(tableBox(0, 0, 300, 300))
        let picture = editor.insert(.picture(Picture(frame: tableBox(600, 0, 90, 90), asset: "p")))
        let table = editor.insert(.table(Table(frame: tableBox(0, 600, 200, 100), rows: 1, columns: 2)))
        let cells = [
            editor.insert(.sticky(Sticky(frame: tableBox(10, 610, 50, 50)))),
            editor.insert(.shape(Shape(kind: .ellipse, frame: tableBox(110, 610, 50, 50)))),
        ]
        for (column, id) in cells.enumerated() {
            editor.selection = [id]
            editor.put(in: CellAnchor(table: table, row: 0, column: column))
        }
        #expect(names(Set([frame, picture, table] + cells)).isEmpty)
    }

    @Test func withNothingSelectedOnlyMapsAreMeant() {
        _ = node("A", 0, 0)
        editor.insert(.sticky(Sticky(frame: tableBox(500, 0, 90, 90), text: "Shopping")))
        #expect(names([]) == ["A"])
    }

    @Test func linesDrawnByHandKeepWhatTheySayInANewTheme() {
        let nodes = [node("A", 0, 0), node("B", 300, 0)]
        func drawn(_ width: Double, _ dash: LineDash?) -> UUID {
            let id = editor.arrow(nodes[0], nodes[1])
            editor.selection = [id]
            editor.setLineStyle { ($0.lineWidth, $0.dash) = (width, dash) }
            return id
        }
        let ids = [drawn(4, nil), drawn(2, .dashed), drawn(2, .dotted), drawn(2, nil)]
        editor.selection = []
        editor.setMapTheme(.candy)
        #expect(ids.map { editor.item($0)?.meta.mapPart?.line } == [.strong, .dashed, .dashed, .solid])
    }

    @Test func aNoteThatBecomesANodeGetsItsColor() {
        let note = editor.insert(.sticky(Sticky(frame: tableBox(0, 0, 90, 90), text: "Hub")))
        editor.selection = [note]
        editor.setNodeKind(.main)
        guard case .sticky(let now) = editor.item(note)?.content else { return }
        #expect(now.color == MapTheme.earth.node(.main).fill)
    }

    @Test func aCircleKeepsItsMiddleWhenItsKindChanges() {
        let id = node("Hub", 500, 300)
        editor.selection = [id]
        editor.setNodeKind(.main)
        #expect(box(id).width > 130 && box(id).center.distance(to: Point(x: 500, y: 300)) < 0.01)
        #expect(abs(box(id).width - box(id).height) < 0.01, "and is still a circle")
        guard case .shape(let shape) = editor.item(id)?.content else { return }
        #expect(shape.textStyle.bold)
    }

    // MARK: Setting it out

    @Test(arguments: [false, true])
    func arrangingKeepsThePlaceAndTheSidesAndSizes(isLeftFirst: Bool) {
        let hub = node("Hub", 5_000, 3_000)
        let sides = (isLeftFirst ? [-1_000.0, 1_000] : [1_000, -1_000]).map { node("Side", 5_000 + $0, 3_000) }
        let (left, right) = isLeftFirst ? (sides[0], sides[1]) : (sides[1], sides[0])
        for other in sides { editor.arrow(hub, other) }
        let old = editor.knowledgeMap.area
        editor.selection = []
        editor.arrangeMap()
        let new = editor.knowledgeMap.area
        #expect(new.flatMap { area in old.map { $0.center.distance(to: area.center) < 0.01 } } == true)
        #expect(box(left).maxX < box(hub).minX && box(hub).maxX < box(right).minX)
        #expect(box(right).minX - box(hub).maxX < 400)
        #expect([hub, right, left].allSatisfy { box($0).width == 120 })
    }

    @Test func onlyTwoAreSetOutTooAndOnlyRealHubsGrow() {
        let (a, b) = (node("A", 0, 0), node("B", 20, 0))
        editor.arrow(a, b)
        editor.arrangeMap()
        #expect(!box(a).isWithin(10, of: box(b)))
        let (c, d) = (node("C", 0, 400), node("D", 0, 800))
        editor.arrow(b, c)
        editor.selection = []
        editor.arrangeMap(biggerHubs: true)
        #expect(box(b).width == 120, "two lines are nothing special")
        editor.arrow(b, d)
        editor.selection = []
        editor.arrangeMap(biggerHubs: true)
        #expect(box(b).width > 125 && box(a).width == 120)
    }

    @Test func aHubThatIsNoCircleKeepsItsShape() {
        let ids = (0..<5).map { i in
            editor.insert(.shape(Shape(kind: .rectangle, frame: tableBox(Double(i) * 200, 0, 150, 60), text: "\(i)")))
        }
        for id in ids.dropFirst() { editor.arrow(ids[0], id) }
        editor.selection = Set(ids)
        editor.setNodeKind(.item)
        editor.arrangeMap(biggerHubs: true)
        #expect(box(ids[0]).width == 150 && box(ids[0]).height == 60)
    }

    @Test func aLineGoesAroundWhatIsInItsWayUnlessItHasARouteOfItsOwn() throws {
        let (a, b, c) = (node("A", 0, 0), node("B", 300, 0), node("C", 600, 0))
        editor.selection = [a, b, c]
        editor.setLocked(true)
        let (free, cornered, short) = (editor.arrow(a, c), editor.arrow(a, c), editor.arrow(a, b))
        editor.selection = [cornered]
        editor.setLineStyle { $0.route = .elbow }
        editor.selection = [a, b, c]
        editor.arrangeMap()
        #expect(try line(free).polyline.allSatisfy { $0.distance(to: Point(x: 300, y: 0)) > 60 })
        #expect(try line(free).route == .curved && line(cornered).route == .elbow && line(short).route == .straight)
        #expect(try line(cornered).bend == nil)
    }

    @Test func theTextIsInReadingOrderAndGoesAlongTheArrows() {
        let (a, b, c, d) = (node("A", 0, 0), node("B", 300, 0), node("C", 0, 400), node("D", 300, 400))
        editor.arrow(c, d)
        let back = editor.arrow(a, b)
        editor.selection = [back]
        editor.setLineStyle { ($0.start.arrow, $0.end.arrow) = (true, false) }
        editor.selection = [a, b, c, d]
        #expect(MapDraft(editor.knowledgeMap).text.written == "B -> A\nC -> D")
    }

    @Test func thePictureOfAMapHasLinesFromEdgeToEdge() {
        let map = MapDraft().result(KnowledgeText("A -> B"), theme: .earth, biggerHubs: false)
        for item in map.board.items {
            guard case .connector(let line) = item.content else { continue }
            let ends = map.nodes.map(\.frame)
            #expect(abs(line.start.point.distance(to: ends[0].center) - ends[0].width / 2) < 0.01)
            #expect(abs(line.end.point.distance(to: ends[1].center) - ends[1].width / 2) < 0.01)
        }
    }
}
