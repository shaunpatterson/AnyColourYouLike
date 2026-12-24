#if canImport(AppKit)
    import AnyColourCore
    import AppKit
    import Foundation
    import Testing

    @testable import AnyColourUI

    /// Plays nothing, but remembers what it was told.
    @MainActor
    private final class FakeEngine: MediaEngine {
        private(set) var isPlaying = false
        private(set) var position = 0.0
        let length = 10.0
        var isMuted = false

        func play() { isPlaying = true }
        func pause() { isPlaying = false }
        func seek(to seconds: TimeInterval) { position = seconds }
    }

    @MainActor
    private struct Player {
        let model: AppModel
        let editor: Editor
        let engine = FakeEngine()
        let item: UUID

        /// A board with a playing card at the origin.
        init() async throws {
            model = try AppModel(root: temporaryRoot())
            await model.newBoard()
            editor = try #require(model.editor)
            item = Self.card(on: editor)
            start(item, engine)
        }

        static func card(on editor: Editor) -> UUID {
            let frame = Rect(x: 0, y: 0, width: 300, height: 200)
            return editor.insert(.file(FileCard(frame: frame, asset: "none", name: "clip.mov")))
        }

        func start(_ item: UUID, _ engine: FakeEngine) {
            model.start(MediaPlayback(item: item, name: "clip.mov", engine: engine))
        }

        /// Lets changes made so far reach whoever is watching the board.
        func settle() async { for _ in 0..<20 { await Task.yield() } }

        var hasStopped: Bool { model.playback == nil && !engine.isPlaying }
    }

    @MainActor
    @Suite(.oneWindow)
    struct PlaybackTests {
        @Test
        func onlyOnePlaysAtATime() async throws {
            let player = try await Player()
            let second = FakeEngine()
            let other = Player.card(on: player.editor)
            player.start(other, second)
            #expect(!player.engine.isPlaying && second.isPlaying)
            #expect(player.model.playback?.item == other)
            await player.model.close()
            #expect(!second.isPlaying && player.model.playback == nil, "closing the board stops it")
        }

        @Test
        func deletingTheCardStopsItAndOtherChangesDoNot() async throws {
            let player = try await Player()
            player.editor.move(by: Point(x: 50, y: 0))
            await player.settle()
            #expect(player.engine.isPlaying)
            player.editor.selection = [player.item]
            player.editor.delete()
            await player.settle()
            #expect(player.hasStopped)
            await player.model.close()
        }

        @Test
        func hidingItsLayerStopsIt() async throws {
            let player = try await Player()
            let layer = Layer(name: "Films")
            player.editor.change { board in
                board.layers = [layer]
                board.items[0].meta.layer = layer.id
            }
            await player.settle()
            #expect(player.engine.isPlaying)
            player.editor.setLayer(layer.id, hidden: true)
            await player.settle()
            #expect(player.hasStopped)
            // Nor can it be started while it is hidden.
            player.start(player.item, player.engine)
            #expect(player.hasStopped)
            await player.model.close()
        }

        @Test
        func aPresentationStopsItOnLeaving() async throws {
            let player = try await Player()
            player.editor.change { board in
                board.scenes = [
                    BoardScene(name: "film", rect: Rect(x: -50, y: -50, width: 500, height: 400)),
                    BoardScene(name: "elsewhere", rect: Rect(x: 900, y: 0, width: 500, height: 400)),
                ]
            }
            player.model.present(0)
            await player.settle()
            #expect(player.engine.isPlaying)
            #expect(player.model.presentedMedia.isEmpty, "it needs no button while it plays")
            player.model.present(1)
            await player.settle()
            #expect(player.hasStopped && player.model.presentedMedia.isEmpty)
            player.model.present(0)
            #expect(player.model.presentedMedia.map(\.id) == [player.item])
            await player.model.close()
        }

        @Test
        func recordingStopsIt() async throws {
            let player = try await Player()
            player.model.recorder = FakeRecorder()
            await player.model.startRecording()
            #expect(player.hasStopped)
            player.model.cancelRecording()
            await player.model.close()
        }

        @Test
        func playingTheSameCardAgainPauses() async throws {
            let player = try await Player()
            player.editor.selection = [player.item]
            #expect(player.model.selectedMedia?.id == player.item, "the menu offers it")
            let card = FileCard(frame: Rect(x: 0, y: 0, width: 1, height: 1), asset: "none", name: "clip.mov")
            #expect(await player.model.play(card, item: player.item))
            #expect(player.model.playback != nil && !player.engine.isPlaying)
            #expect(await player.model.play(card, item: player.item))
            #expect(player.engine.isPlaying)
            await player.model.close()
        }

        // MARK: In a window

        private struct Showing {
            let harness: Harness
            let stage: MediaStage
            /// The playing card.
            let item: UUID
        }

        private func playInWindow(rotation: Double) async throws -> Showing {
            let harness = try Harness(root: temporaryRoot())
            await harness.model.newBoard()
            let canvas = try await harness.canvas()
            await harness.model.insertVideo(try await redMovie(width: 480, height: 320), named: "clip.mov")
            let editor = try #require(harness.model.editor)
            let id = try #require(editor.board.items.first?.id)
            editor.change { $0.items[0].rotation = rotation }
            let frame = try #require(editor.item(id)?.frame)
            let centre = try #require(harness.model.controller).viewport.toView(frame.center)
            try await harness.drag([(centre.x, centre.y)], clicks: 2)
            let stage = try #require(canvas.subviews.lazy.compactMap { $0 as? MediaStage }.first)
            try await harness.until("the video is on its card") { stage.screen.player != nil && !stage.isHidden }
            return Showing(harness: harness, stage: stage, item: id)
        }

        @Test
        func theVideoFollowsItsCardOnScreen() async throws {
            let showing = try await playInWindow(rotation: 0.6)
            let (harness, stage) = (showing.harness, showing.stage)
            let controller = try #require(harness.model.controller)
            let film: CALayer = stage.screen.film
            #expect(harness.window.attachedSheet == nil, "it plays on the board")
            #expect(stage.bounds.size == stage.superview?.bounds.size)
            controller.viewport = Viewport(origin: Point(x: controller.viewport.origin.x + 30, y: 12), zoom: 0.7)
            let item = try #require(controller.editor.item(showing.item))
            func corner(_ x: Double, _ y: Double) -> Point {
                let p = film.convert(
                    CGPoint(x: x * film.bounds.width, y: y * film.bounds.height), to: film.superlayer)
                return Point(x: p.x, y: p.y)
            }
            func expected(_ handle: Handle) -> Point {
                controller.viewport.toView(
                    handle.point(in: item.frame).rotated(by: item.rotation, around: item.frame.center))
            }
            try await harness.until("the video has moved with the board") {
                corner(0, 0).distance(to: expected(.topLeft)) < 0.01
            }
            #expect(corner(1, 0).distance(to: expected(.topRight)) < 0.01)
            #expect(corner(1, 1).distance(to: expected(.bottomRight)) < 0.01)
            await harness.close()
        }

        @Test
        func whatIsInFrontOfTheVideoIsDrawnOverItAndCanBePicked() async throws {
            let showing = try await playInWindow(rotation: 0)
            let harness = showing.harness
            let controller = try #require(harness.model.controller)
            let centre = try #require(controller.editor.item(showing.item)?.frame.center)
            let note = controller.editor.insert(
                .sticky(
                    Sticky(
                        frame: Rect(x: centre.x - 40, y: centre.y - 40, width: 80, height: 80),
                        color: RGBA(r: 0, g: 0, b: 1))))
            controller.editor.selection = []
            let front = showing.stage.front
            func shade(_ point: Point) throws -> NSColor {
                let bitmap = try #require(front.bitmapImageRepForCachingDisplay(in: front.bounds))
                front.cacheDisplay(in: front.bounds, to: bitmap)
                let place = controller.viewport.toView(point)
                let scale = Double(bitmap.pixelsWide) / front.bounds.width
                return try #require(bitmap.colorAt(x: Int(place.x * scale), y: Int(place.y * scale)))
            }
            let over = try shade(centre)
            #expect(over.alphaComponent > 0.9 && over.blueComponent > 2 * over.redComponent)
            #expect(try shade(Point(x: centre.x - 150, y: centre.y)).alphaComponent < 0.1, "the video shows elsewhere")

            let place = controller.viewport.toView(centre)
            try await harness.drag([(place.x, place.y)], clicks: 1)
            #expect(controller.editor.selection == [note])
            await harness.close()
        }

        @Test
        func expandingHandsTheVideoToTheFullPlayerAndBack() async throws {
            let showing = try await playInWindow(rotation: 0)
            let (harness, stage) = (showing.harness, showing.stage)
            let playback = try #require(harness.model.playback)
            playback.expanded = true
            try await harness.until("the full player is open") { harness.window.attachedSheet != nil }
            try await harness.until("the card lets go of the video") { stage.screen.player == nil }
            playback.expanded = false
            try await harness.until("the video is back on its card") { stage.screen.player === playback.film }
            harness.model.stopPlayback()
            try await harness.until("the poster shows again") { stage.isHidden }
            await harness.close()
        }
    }
#endif
