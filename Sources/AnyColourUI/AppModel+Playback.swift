import AnyColourCore
import Foundation
import Observation

extension AppModel {
    /// Plays a voice note or video on its card, or pauses the one already there. False when the file does not play.
    func play(_ card: FileCard, item: UUID) async -> Bool {
        if let playback, playback.item == item {
            playback.toggle()
            return true
        }
        guard let clip = await mediaClip(for: card, item: item) else { return false }
        start(MediaPlayback(clip))
        return true
    }

    /// Only one plays at a time, and only while its card can be seen on the board.
    func start(_ next: MediaPlayback) {
        guard mayPlay(next.item) else { return }
        stopPlayback()
        playback = next
        // The microphone has its own arrangement with the speaker.
        if recording == nil { Speaker.prepare() }
        next.engine.play()
        watch(next)
    }

    func stopPlayback() {
        playback?.engine.pause()
        playback = nil
    }

    private func mayPlay(_ item: UUID) -> Bool { editor?.board.canPlay(item, presenting: presenting) ?? false }

    /// Stops once the card is deleted or hidden, or the presentation goes elsewhere.
    private func watch(_ playing: MediaPlayback) {
        withObservationTracking {
            _ = (editor?.board, presenting)
        } onChange: { [weak self, weak playing] in
            Task { @MainActor in
                guard let self, let playing, self.playback === playing else { return }
                if self.mayPlay(playing.item) { self.watch(playing) } else { self.stopPlayback() }
            }
        }
    }

    /// The voice note or video selected on its own, if there is one.
    var selectedMedia: Item? {
        guard let items = editor?.selectedItems, items.count == 1, items[0].isMedia else { return nil }
        return items[0]
    }

    /// Voice notes and videos in the scene being presented that are not playing.
    var presentedMedia: [Item] {
        guard let presenting, let board = editor?.board else { return [] }
        return board.visibleItems.filter {
            $0.isMedia && $0.id != playback?.item && board.canPlay($0.id, presenting: presenting)
        }
    }
}

extension Item {
    /// Whether the card's name says it plays. Only reading the file tells for certain.
    var isMedia: Bool {
        guard case .file(let card) = content else { return false }
        return MediaKind(fileName: card.name) != nil || MediaFiles.isVoiceNote(card.name)
    }
}
