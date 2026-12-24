import Foundation
import Testing

@testable import AnyColourCore

private let controls = MediaPlacement.Controls(minimumWidth: 200, maximumWidth: 400, height: 50, coverCard: false)
private let canvas = Rect(x: 0, y: 0, width: 1_000, height: 800)

private func video(_ frame: Rect, rotation: Double = 0, layer: UUID? = nil) -> Item {
    Item(
        content: .file(FileCard(frame: frame, asset: "a", name: "clip.mov")), rotation: rotation,
        meta: ItemMeta(layer: layer))
}

private func note(_ frame: Rect) -> Item { Item(content: .sticky(Sticky(frame: frame))) }

private func place(_ item: Item, front: [Item] = [], viewport: Viewport = Viewport()) -> MediaPlacement {
    MediaPlacement(of: item, in: front, viewport: viewport, width: canvas.width, height: canvas.height)
}

private func contains(_ outer: Rect, _ inner: Rect) -> Bool {
    outer.contains(Point(x: inner.minX, y: inner.minY)) && outer.contains(Point(x: inner.maxX, y: inner.maxY))
}

private func isClose(_ a: Point, _ b: Point) -> Bool { a.distance(to: b) < 1e-6 }

// MARK: Following the card

@Test(arguments: [0.05, 0.5, 1, 3], [0, 0.4, .pi / 2, -2.5])
func theVideoCoversItsCardAtAnyZoomAndAngle(zoom: Double, angle: Double) {
    let item = video(Rect(x: 100, y: 60, width: 320, height: 180), rotation: angle)
    let viewport = Viewport(origin: Point(x: 40, y: -30), zoom: zoom)
    let corners = place(item, viewport: viewport).corners

    let onBoard = [Point(x: 100, y: 60), Point(x: 420, y: 60), Point(x: 420, y: 240), Point(x: 100, y: 240)]
    for (corner, point) in zip(corners, onBoard) {
        #expect(isClose(corner, viewport.toView(point.rotated(by: angle, around: Point(x: 260, y: 150)))))
    }
}

@Test func aQuarterTurnIsClockwise() {
    let corners = place(video(Rect(x: 0, y: 0, width: 200, height: 100), rotation: .pi / 2)).corners
    #expect(isClose(corners[0], Point(x: 150, y: -50)), "the top left corner goes to the top right")
}

// MARK: Where the controls go

@Test func controlsSitAtTheFootOfTheVideo() throws {
    let bar = try #require(place(video(Rect(x: 100, y: 100, width: 480, height: 270))).controls(controls))
    #expect(bar == Rect(x: 140, y: 312, width: 400, height: 50))
}

@Test func controlsOfATurnedVideoStayOnIt() throws {
    let frame = Rect(x: 200, y: 300, width: 480, height: 200)
    let placed = place(video(frame, rotation: .pi / 2))
    let bar = try #require(
        placed.controls(
            MediaPlacement.Controls(
                minimumWidth: 150, maximumWidth: 400, height: 50, coverCard: false)))
    // The card is now 200 wide and 480 tall about the same middle.
    #expect(contains(Rect(x: 340, y: 160, width: 200, height: 480), bar))
    #expect(bar.maxY > 600, "still at the foot")
}

@Test func controlsStayOnScreenWhenTheVideoIsLargerThanIt() throws {
    let viewport = Viewport(origin: Point(x: 200, y: 150), zoom: 8)
    let bar = try #require(
        place(video(Rect(x: 0, y: 0, width: 640, height: 480)), viewport: viewport).controls(controls))
    #expect(contains(canvas, bar))
    #expect(bar.midX == 500 && bar.maxY > 700)
}

@Test func controlsGoBesideAVideoTooSmallForThem() throws {
    let small = Rect(x: 400, y: 300, width: 100, height: 60)
    let bar = try #require(place(video(small)).controls(controls))
    #expect(bar.overlap(with: small) == 0)
    #expect(bar.width == 200 && bar.midX == 450)
    // At the foot of the canvas they go above instead.
    let low = Rect(x: 400, y: 735, width: 100, height: 60)
    let above = try #require(
        place(video(low), front: [note(Rect(x: 0, y: 797, width: 1_000, height: 3))]).controls(controls))
    #expect(above.maxY <= low.minY)
}

@Test func controlsKeepOffItemsInFront() throws {
    let card = video(Rect(x: 100, y: 100, width: 480, height: 270))
    let atFoot = note(Rect(x: 200, y: 320, width: 40, height: 40))
    let top = try #require(place(card, front: [atFoot]).controls(controls))
    #expect(top.minY == 108, "the head of the video is free")
    let atHead = note(Rect(x: 200, y: 110, width: 40, height: 40))
    let below = try #require(place(card, front: [atFoot, atHead]).controls(controls))
    #expect(below.minY >= 370)
}

@Test func aVoiceNoteIsReplacedByItsControls() throws {
    let card = Rect(x: 100, y: 100, width: 260, height: 56)
    let size = MediaPlacement.Controls(minimumWidth: 200, maximumWidth: 400, height: 48, coverCard: true)
    let bar = try #require(place(video(card)).controls(size))
    #expect(contains(card, bar))
}

@Test func aVideoOutOfSightHasNoControls() {
    let item = video(Rect(x: 2_000, y: 0, width: 100, height: 100))
    #expect(place(item).controls(controls) == nil)
    #expect(place(item, viewport: Viewport(origin: Point(x: 1_800, y: -50))).controls(controls) != nil)
}

// MARK: Whether it may play

@Test func onlyACardInSightMayPlay() {
    let layer = Layer(name: "Films")
    let card = video(Rect(x: 0, y: 0, width: 100, height: 100), layer: layer.id)
    let sticky = note(Rect(x: 0, y: 0, width: 100, height: 100))
    var board = Board(title: "t", items: [card, sticky], layers: [layer])
    #expect(board.canPlay(card.id))
    #expect(!board.canPlay(sticky.id) && !board.canPlay(UUID()))
    board.layers[0].hidden = true
    #expect(!board.canPlay(card.id))
}

@Test func aPresentationPlaysWhatItsSceneShows() {
    let card = video(Rect(x: 0, y: 0, width: 100, height: 100))
    let scenes = [
        BoardScene(name: "on", rect: Rect(x: 50, y: 50, width: 400, height: 300)),
        BoardScene(name: "beside", rect: Rect(x: 100, y: 0, width: 400, height: 300)),
    ]
    let board = Board(title: "t", items: [card], scenes: scenes)
    #expect(board.canPlay(card.id, presenting: 0))
    #expect(!board.canPlay(card.id, presenting: 1), "touching the edge is not on the scene")
    #expect(board.canPlay(card.id, presenting: 9), "a scene deleted meanwhile hides nothing")
}

@Test func itemsInFrontAreTheVisibleOnesAbove() {
    let hidden = Layer(name: "h", hidden: true)
    let frame = Rect(x: 0, y: 0, width: 10, height: 10)
    let (back, card, front, unseen) = (note(frame), video(frame), note(frame), video(frame, layer: hidden.id))
    let board = Board(title: "t", items: [back, card, unseen, front], layers: [hidden])
    #expect(board.items(inFrontOf: card.id).map(\.id) == [front.id])
}
