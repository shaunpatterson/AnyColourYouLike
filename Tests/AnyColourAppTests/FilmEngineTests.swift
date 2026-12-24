#if canImport(AppKit)
    import AVFoundation
    import Foundation
    import Testing

    @testable import AnyColourUI

    @MainActor
    @Suite
    struct FilmEngineTests {
        @Test
        func scrubbingAVideoShowsWhereItIsGoing() async throws {
            let url = URL.temporaryDirectory.appending(path: "scrub-\(UUID().uuidString).mov")
            defer { try? FileManager.default.removeItem(at: url) }
            try await redMovie(width: 64, height: 48).write(to: url, options: .atomic)
            let engine = FilmEngine(url: url)
            _ = try await engine.player.currentItem?.asset.load(.duration)
            engine.seek(to: 0.25)
            engine.seek(to: 0.5)
            #expect(engine.position == 0.5, "not back at the start while the picture catches up")
            engine.isMuted = true
            #expect(engine.player.isMuted && !engine.isPlaying)
        }
    }
#endif
