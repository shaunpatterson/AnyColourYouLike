import AnyColourCore
import Foundation
import Testing

private func shape(_ x: Double, _ y: Double, _ width: Double, _ height: Double) -> Item {
    Item(content: .shape(Shape(kind: .rectangle, frame: Rect(x: x, y: y, width: width, height: height))))
}

private func controller(_ items: [Item]) -> CanvasController {
    CanvasController(editor: Editor(board: Board(title: "t", items: items)))
}

private func drag(_ c: CanvasController, from a: Point, to b: Point) {
    c.pointerDown(at: a, time: 0)
    c.pointerMoved(to: b, time: 0.1)
    c.pointerUp(at: b, time: 0.2)
}

struct ViewportTests {
    @Test func panningKeepsTheBoardUnderTheHand() {
        let c = controller([])
        c.viewport = Viewport(origin: at(30, 40), zoom: 4)
        c.tool = .hand
        let held = c.viewport.toBoard(at(100, 80))
        drag(c, from: at(100, 80), to: at(160, 20))
        #expect(c.viewport.toBoard(at(160, 20)) == held)
    }

    @Test(arguments: [Rect(x: 100, y: -50, width: 400, height: 100), Rect(x: -9, y: 7, width: 0.5, height: 0.8)])
    func showingAPlaceCentresAllOfIt(place: Rect) {
        var viewport = Viewport(origin: at(5_000, 5_000), zoom: 3)
        viewport.show(place, viewWidth: 800, viewHeight: 600)
        #expect(viewport.toView(place.center).distance(to: at(400, 300)) < 1e-9)
        let corner = viewport.toView(at(place.minX, place.minY))
        #expect(corner.x >= 0 && corner.y >= 0)
        #expect(corner.x == 0 || viewport.zoom == Viewport.zoomRange.upperBound, "no smaller than it has to be")
    }

    @Test func thereIsNothingToShowInAPlaceOrWindowWithoutSize() {
        for (width, height, view) in [(0.0, 10.0, 800.0), (10, 0, 800), (10, 10, 0)] {
            var viewport = Viewport(origin: at(1, 2), zoom: 3)
            viewport.show(Rect(x: 0, y: 0, width: width, height: height), viewWidth: view, viewHeight: 600)
            viewport.show(Rect(x: 0, y: 0, width: width, height: height), viewWidth: 600, viewHeight: view)
            #expect(viewport == Viewport(origin: at(1, 2), zoom: 3))
        }
    }

    /// Each handle is where it is drawn, and moves its own sides and no others.
    @Test(arguments: [
        (at(100, 200), Rect(x: 90, y: 180, width: 210, height: 120)),
        (at(300, 200), Rect(x: 100, y: 180, width: 190, height: 120)),
        (at(100, 300), Rect(x: 90, y: 200, width: 210, height: 80)),
        (at(300, 300), Rect(x: 100, y: 200, width: 190, height: 80)),
        (at(200, 200), Rect(x: 100, y: 180, width: 200, height: 120)),
        (at(200, 300), Rect(x: 100, y: 200, width: 200, height: 80)),
        (at(100, 250), Rect(x: 90, y: 200, width: 210, height: 100)),
        (at(300, 250), Rect(x: 100, y: 200, width: 190, height: 100)),
    ])
    func everyHandleMovesItsOwnSides(grip: Point, resized: Rect) {
        let c = controller([shape(100, 200, 200, 100)])
        c.snapsToItems = false
        c.editor.selectAll()
        drag(c, from: grip, to: grip + at(-10, -20))
        #expect(c.editor.board.items[0].frame == resized)
    }

    /// The corner opposite the one dragged stays, whichever way the box is pulled.
    @Test(arguments: [
        (at(100, 200), Rect(x: -100, y: 100, width: 400, height: 200)),
        (at(300, 300), Rect(x: 100, y: 200, width: 400, height: 200)),
        (at(300, 200), Rect(x: 100, y: 100, width: 400, height: 200)),
    ])
    func aCornerKeptInProportionGrowsAwayFromTheOppositeOne(grip: Point, resized: Rect) {
        let c = controller([shape(100, 200, 200, 100)])
        c.editor.selectAll()
        c.constrains = true
        let centre = at(200, 250)
        drag(c, from: grip, to: grip + at(grip.x < centre.x ? -200 : 200, 0))
        #expect(c.editor.board.items[0].frame == resized)
    }
}

struct ReachTests {
    /// How near counts as touching is measured on the screen, so that it does not depend on the zoom.
    @Test(arguments: [0.1, 1, 8])
    func reachIsTheSameAtAnyZoom(zoom: Double) {
        let item = shape(0, 0, 1_000, 1_000)
        let c = controller([item])
        c.viewport.zoom = zoom
        let edge = c.viewport.toView(at(1_000, 500))
        let (near, far) = (edge + at(5, 0), edge + at(9, 0))
        for (place, hits) in [(near, true), (far, false)] {
            c.editor.selection = []
            c.pointerDown(at: place, time: 0)
            c.pointerUp(at: place, time: 0.1)
            #expect(c.editor.selection.isEmpty != hits)

            c.tool = .connector(arrow: true)
            drag(c, from: edge + at(400, 0), to: place)
            guard case .connector(let line) = c.editor.board.items.last?.content else { continue }
            #expect((line.end.item == item.id) == hits)
            c.editor.undo()
        }
        c.doubleClick(at: near)
        #expect(c.editingItem == item.id)
        c.editingItem = nil
        c.doubleClick(at: far)
        #expect(c.editor.board.items.count == 2, "a text box on empty canvas")
    }
}
