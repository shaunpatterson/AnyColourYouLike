import AnyColourCore
import SwiftUI

/// Recording and playback over the canvas.
struct MediaPresentation: ViewModifier {
    let model: AppModel
    let controller: CanvasController

    func body(content: Content) -> some View {
        content
            .overlay { PresentedPlayButtons(model: model, controller: controller) }
            .overlay { InlinePlayer(model: model, controller: controller) }
            .overlay(alignment: .top) {
                if let recording = model.recording { RecordingBar(model: model, started: recording.started) }
            }
            .sheet(isPresented: expanded) {
                if let playback = model.playback, let player = playback.film {
                    VideoSheet(name: playback.name, player: player)
                }
            }
            .task(id: model.missingPosters) { await model.loadPosters() }
    }

    private var expanded: Binding<Bool> {
        Binding(get: { model.playback?.expanded ?? false }, set: { model.playback?.expanded = $0 })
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
