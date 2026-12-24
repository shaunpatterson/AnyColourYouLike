import AVFoundation
import Foundation
import Observation

/// Something that plays, whichever framework plays it. It announces nothing, so its controls look at it often.
@MainActor
protocol MediaEngine: AnyObject {
    var isPlaying: Bool { get }
    /// Seconds from the start.
    var position: TimeInterval { get }
    /// Seconds in all; zero until that is known.
    var length: TimeInterval { get }
    var isMuted: Bool { get set }

    /// Carries on from `position`, or starts again once it has reached the end.
    func play()
    func pause()
    func seek(to seconds: TimeInterval)
}

final class SoundEngine: MediaEngine {
    private let player: AVAudioPlayer

    init(_ player: AVAudioPlayer) { self.player = player }

    var isPlaying: Bool { player.isPlaying }
    var position: TimeInterval { player.currentTime }
    var length: TimeInterval { player.duration }
    var isMuted: Bool {
        get { player.volume == 0 }
        set { player.volume = newValue ? 0 : 1 }
    }

    func play() { player.play() }
    func pause() { player.pause() }
    func seek(to seconds: TimeInterval) { player.currentTime = seconds }
}

final class FilmEngine: MediaEngine {
    /// Closer to the end than this counts as finished.
    private static let slack = 0.05
    private static let timescale: CMTimeScale = 600

    let player: AVPlayer
    /// Where a seek still under way is going, so that the slider does not jump back meanwhile.
    private var target: (seconds: TimeInterval, id: UUID)?

    init(url: URL) { player = AVPlayer(url: url) }

    var isPlaying: Bool { player.timeControlStatus != .paused }
    var position: TimeInterval { target?.seconds ?? max(0, player.currentTime().seconds) }
    var length: TimeInterval {
        let seconds = player.currentItem?.duration.seconds ?? 0
        return seconds.isFinite ? seconds : 0
    }
    var isMuted: Bool {
        get { player.isMuted }
        set { player.isMuted = newValue }
    }

    func play() {
        if length > 0, position >= length - Self.slack { seek(to: 0) }
        player.play()
    }

    func pause() { player.pause() }

    func seek(to seconds: TimeInterval) {
        let id = UUID()
        target = (seconds, id)
        let time = CMTime(seconds: seconds, preferredTimescale: Self.timescale)
        Task {
            await player.seek(to: time, toleranceBefore: .zero, toleranceAfter: .zero)
            if target?.id == id { target = nil }
        }
    }
}

/// The one card that is playing on the board.
@MainActor
@Observable
final class MediaPlayback {
    /// The card it is played on.
    let item: UUID
    let name: String
    let engine: any MediaEngine
    /// Whether a video is in the full player rather than on its card.
    var expanded = false

    init(item: UUID, name: String, engine: any MediaEngine) {
        (self.item, self.name, self.engine) = (item, name, engine)
    }

    convenience init(_ clip: MediaClip) {
        let made: any MediaEngine =
            switch clip.source {
            case .audio(let player): SoundEngine(player)
            case .video(let url): FilmEngine(url: url)
            }
        self.init(item: clip.id, name: clip.name, engine: made)
    }

    /// Shows the video; `nil` for sound.
    var film: AVPlayer? { (engine as? FilmEngine)?.player }

    func toggle() {
        if engine.isPlaying { engine.pause() } else { engine.play() }
    }
}
