import AnyColourCore
import SwiftUI

/// The controls of the card that is playing, kept on or beside it as the board moves.
struct InlinePlayer: View {
    let model: AppModel
    let controller: CanvasController

    /// Room kept for the presentation controls at the foot of the canvas.
    private static let presentationBar = 76.0

    var body: some View {
        if let playback = model.playback, !playback.expanded, let item = controller.editor.item(playback.item) {
            GeometryReader { canvas in
                let foot = model.presenting == nil ? 0 : Self.presentationBar
                let placement = MediaPlacement(
                    of: item, in: controller.editor.board.items(inFrontOf: item.id), viewport: controller.viewport,
                    width: canvas.size.width, height: canvas.size.height - foot)
                if let place = placement.controls(PlayerBar.size(film: playback.film != nil)) {
                    PlayerBar(playback: playback, width: place.width) { model.stopPlayback() }
                        .frame(width: place.width, height: place.height)
                        .position(x: place.midX, y: place.midY)
                }
            }
            .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        }
    }
}

/// Play, pause, progress and sound for whatever is playing.
struct PlayerBar: View {
    let playback: MediaPlayback
    let width: Double
    let close: () -> Void

    private static let spacing = 4.0
    private static let sideMargin = 8.0
    private static let sliderWidth = 64.0
    private static let clockWidth = 88.0
    /// Often enough for the progress to look steady.
    private static let refresh = 0.1

    static func size(film: Bool) -> MediaPlacement.Controls {
        let buttons = film ? 4.0 : 3.0
        return MediaPlacement.Controls(
            minimumWidth: buttons * (HitTarget.side + spacing) + sliderWidth + 2 * sideMargin,
            maximumWidth: 480, height: HitTarget.side + spacing, coverCard: !film)
    }

    var body: some View {
        TimelineView(.periodic(from: .now, by: Self.refresh)) { _ in
            let engine = playback.engine
            HStack(spacing: Self.spacing) {
                Button(engine.isPlaying ? "Pause" : "Play", systemImage: engine.isPlaying ? "pause.fill" : "play.fill")
                {
                    playback.toggle()
                }
                .accessibilityIdentifier("mediaPlayPause")
                scrubber(engine)
                if width >= Self.size(film: playback.film != nil).minimumWidth + Self.clockWidth {
                    Text("\(MediaFiles.clock(engine.position)) / \(MediaFiles.clock(engine.length))")
                        .font(.caption)
                        .monospacedDigit()
                        .lineLimit(1)
                        .accessibilityHidden(true)
                }
                Button(
                    engine.isMuted ? "Unmute" : "Mute",
                    systemImage: engine.isMuted ? "speaker.slash.fill" : "speaker.wave.2.fill"
                ) { engine.isMuted.toggle() }
                if playback.film != nil {
                    Button("Open Full Player", systemImage: "arrow.up.left.and.arrow.down.right") {
                        playback.expanded = true
                    }
                    .accessibilityIdentifier("mediaExpand")
                }
                Button("Close Player", systemImage: "xmark", action: close)
                    .accessibilityIdentifier("mediaClose")
            }
        }
        .buttonStyle(IconButtonStyle())
        .padding(.horizontal, Self.sideMargin)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 10))
        .accessibilityElement(children: .contain)
        .accessibilityLabel("\(playback.name) player")
    }

    private func scrubber(_ engine: any MediaEngine) -> some View {
        let length = engine.length
        return Slider(
            value: Binding(get: { min(engine.position, length) }, set: { engine.seek(to: $0) }),
            in: 0...max(length, Self.refresh)
        ) { Text("Position") }
        .labelsHidden()
        .controlSize(.small)
        .disabled(length <= 0)
        .accessibilityValue("\(MediaFiles.clock(engine.position)) of \(MediaFiles.clock(length))")
        .accessibilityIdentifier("mediaPosition")
    }
}
