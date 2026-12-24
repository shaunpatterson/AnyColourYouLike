#if canImport(AppKit)
    import AnyColourCanvas
    import AnyColourCore
    import AppKit
    import Foundation
    import Testing

    @testable import AnyColourUI

    @MainActor
    private func openBoard(_ recorder: FakeRecorder = FakeRecorder()) async throws -> AppModel {
        let model = try AppModel(root: temporaryRoot())
        model.recorder = recorder
        await model.newBoard()
        return model
    }

    @MainActor
    private func cards(_ model: AppModel) -> [FileCard] {
        (model.editor?.board.items ?? []).compactMap { item in
            if case .file(let card) = item.content { card } else { nil }
        }
    }

    @MainActor
    @Suite(.oneWindow)
    struct MediaTests {
        @Test
        func clockAndNames() {
            #expect(MediaFiles.voiceNoteName(12.3) == "Voice note 0:12")
            #expect(MediaFiles.clock(75) == "1:15")
            #expect(MediaFiles.clock(.nan) == "0:00")
            #expect(MediaFiles.clock(-4) == "0:00")
        }

        @Test
        func recordingBecomesAVoiceNoteThatPlays() async throws {
            let recorder = FakeRecorder()
            let model = try await openBoard(recorder)
            await model.startRecording()
            #expect(model.recording != nil)
            await model.startRecording()  // A second press changes nothing.
            await model.finishRecording()

            let card = try #require(cards(model).first)
            #expect(card.name == "Voice note 0:12")
            #expect(model.recording == nil)
            #expect(recorder.stops == 1)
            let temporary = try #require(recorder.url)
            #expect(!FileManager.default.fileExists(atPath: temporary.path))
            let clip = try #require(await model.mediaClip(for: card, item: UUID()))
            let length = try #require(soundLength(clip), "a voice note plays as audio")
            #expect(abs(length - 12) < 0.2)
            await model.close()
        }

        @Test
        func refusedMicrophoneSaysSo() async throws {
            let recorder = FakeRecorder()
            recorder.allowed = false
            let model = try await openBoard(recorder)
            await model.startRecording()
            #expect(model.error?.contains("microphone") == true)
            #expect(model.recording == nil)
            #expect(recorder.url == nil)
            #expect(cards(model).isEmpty)
            await model.close()
        }

        @Test
        func failuresAndCancellingAddNothing() async throws {
            let recorder = FakeRecorder()
            let model = try await openBoard(recorder)
            recorder.broken = true
            await model.startRecording()
            #expect(model.error == "Could not start recording.")
            #expect(model.recording == nil)

            recorder.broken = false
            await model.startRecording()
            let cancelled = try #require(recorder.url)
            model.cancelRecording()
            #expect(!FileManager.default.fileExists(atPath: cancelled.path))

            recorder.seconds = 0
            await model.startRecording()
            await model.finishRecording()
            #expect(model.error == "Nothing was recorded.")
            #expect(cards(model).isEmpty)
            await model.close()
        }

        @Test
        func leavingTheBoardKeepsTheRecording() async throws {
            let model = try await openBoard()
            let board = try #require(model.editor?.board.id)
            await model.startRecording()
            await model.close()
            await model.open(board)
            #expect(cards(model).map(\.name) == ["Voice note 0:12"])
            await model.close()
        }

        @Test
        func videoShowsItsPosterAndPlays() async throws {
            let model = try await openBoard()
            let board = try #require(model.editor?.board.id)
            let movie = try await redMovie(width: 64, height: 48)
            await model.insertVideo(movie, named: "clip.mov")

            let card = try #require(cards(model).first)
            #expect(card.frame.width == 64 && card.frame.height == 48)
            #expect(try await model.library.store(for: board).asset(card.asset) == movie)
            let poster = try #require(model.images[card.asset])
            #expect(poster.width == 64 && poster.height == 48)
            let clip = try #require(await model.mediaClip(for: card, item: UUID()))
            guard case .video(let url) = clip.source else {
                Issue.record("a video card plays as video")
                return
            }
            #expect(try Data(contentsOf: url) == movie)

            let svg = try await exported(model, .svg, of: .board)
            #expect(String(bytes: svg, encoding: .utf8)?.contains("data:image/png") == true)

            // The poster is made again when the board is reopened, and when it goes missing.
            await model.close()
            await model.open(board)
            #expect(model.images[card.asset] != nil)
            model.images[card.asset] = nil
            #expect(model.missingPosters == [card.asset])
            await model.loadPosters()
            #expect(model.images[card.asset] != nil)
            #expect(model.missingPosters.isEmpty)
            await model.close()
        }

        @Test
        func attachedVideoIsShownTheSameWay() async throws {
            let model = try await openBoard()
            await model.attachFile(try await redMovie(width: 960, height: 640), named: "big.mov")
            let card = try #require(cards(model).first)
            #expect(card.frame.width == 480 && card.frame.height == 320)
            #expect(model.images[card.asset] != nil)
            await model.close()
        }

        @Test
        func brokenFilesAreNotPlayed() async throws {
            let model = try await openBoard()
            await model.insertVideo(Data("not a movie".utf8), named: "fake.mov")
            #expect(model.error == "That file is not a video.")
            #expect(cards(model).isEmpty)

            await model.attachFile(Data("let x = 1".utf8), named: "code.ts")
            await model.attachFile(Data("a,b".utf8), named: "table.csv")
            await model.attachFile(Data("plain".utf8), named: "README")
            for card in cards(model) {
                #expect(await model.mediaClip(for: card, item: UUID()) == nil, "\(card.name)")
            }
            #expect(cards(model).count == 3)
            await model.close()
        }

        @Test
        func doubleClickingAVideoPlaysItInPlace() async throws {
            let harness = try Harness(root: temporaryRoot())
            await harness.model.newBoard()
            _ = try await harness.canvas()
            await harness.model.insertVideo(try await redMovie(width: 320, height: 240), named: "clip.mov")
            let controller = try #require(harness.model.controller)
            let card = try #require(cards(harness.model).first)
            // Away from the play badge, the poster's red shows.
            let corner = controller.viewport.toView(Point(x: card.frame.x + 30, y: card.frame.y + 30))
            let colour = try await harness.pixel(corner.x, corner.y)
            // The exact shade depends on the display's colour profile.
            #expect(colour.redComponent > 2 * max(colour.greenComponent, colour.blueComponent))
            let centre = controller.viewport.toView(card.frame.center)
            try await harness.drag([(centre.x, centre.y)], clicks: 2)
            try await harness.until("the video plays") { harness.model.playback?.film != nil }
            #expect(harness.window.attachedSheet == nil)
            await harness.close()
        }
    }
#endif
