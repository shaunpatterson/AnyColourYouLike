import AnyColourCore
import SwiftUI

/// Recording and playback over the canvas.
struct MediaPresentation: ViewModifier {
    let model: AppModel
    let controller: CanvasController
    @Binding var clip: MediaClip?

    func body(content: Content) -> some View {
        content
            .overlay(alignment: .topLeading) { audioPlayer }
            .overlay(alignment: .top) {
                if let recording = model.recording { RecordingBar(model: model, started: recording.started) }
            }
            .sheet(item: video) { clip in
                if case .video(let url) = clip.source { VideoSheet(name: clip.name, url: url) }
            }
            .task(id: model.missingPosters) { await model.loadPosters() }
    }

    /// Over the card it belongs to; it goes away with the card.
    @ViewBuilder private var audioPlayer: some View {
        if let clip, case .audio(let player) = clip.source, let item = controller.editor.item(clip.id) {
            let origin = controller.viewport.toView(Point(x: item.frame.x, y: item.frame.y))
            AudioBar(name: clip.name, player: player) { self.clip = nil }
                .id(ObjectIdentifier(player))
                .offset(x: origin.x, y: origin.y)
        }
    }

    private var video: Binding<MediaClip?> {
        Binding(
            get: {
                if case .video = clip?.source { clip } else { nil }
            },
            set: { clip = $0 })
    }
}

private struct RecordingBar: View {
    let model: AppModel
    let started: Date

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "record.circle.fill").foregroundStyle(.red).accessibilityHidden(true)
            TimelineView(.periodic(from: started, by: 1)) { context in
                Text("Recording \(MediaFiles.clock(context.date.timeIntervalSince(started).rounded(.down)))")
                    .monospacedDigit()
            }
            Button("Stop") { Task { await model.finishRecording() } }
                .accessibilityIdentifier("recording-stop")
            Button("Cancel", role: .cancel) { model.cancelRecording() }
        }
        .padding(10)
        .background(.regularMaterial, in: Capsule())
        .padding(8)
    }
}
