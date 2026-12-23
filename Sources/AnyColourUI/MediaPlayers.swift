import AVKit
import SwiftUI

/// Play, pause and progress for a voice note.
struct AudioBar: View {
    let name: String
    let player: AVAudioPlayer
    let close: () -> Void

    var body: some View {
        // The player announces nothing, so look at it often.
        TimelineView(.periodic(from: .now, by: 0.1)) { _ in
            HStack(spacing: 10) {
                Button(player.isPlaying ? "Pause" : "Play", systemImage: player.isPlaying ? "pause.fill" : "play.fill")
                {
                    if player.isPlaying { player.pause() } else { player.play() }
                }
                ProgressView(value: min(player.currentTime, player.duration), total: player.duration)
                    .frame(width: 140)
                    .accessibilityLabel("\(name) progress")
                Text("\(MediaFiles.clock(player.currentTime)) / \(MediaFiles.clock(player.duration))")
                    .font(.caption)
                    .monospacedDigit()
                Button("Close Player", systemImage: "xmark", action: close)
            }
        }
        .labelStyle(.iconOnly)
        .padding(12)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 10))
        .fixedSize()
        .onAppear {
            Speaker.prepare()
            player.play()
        }
        .onDisappear { player.stop() }
    }
}

/// A video, playing.
struct VideoSheet: View {
    let name: String
    let url: URL
    @Environment(\.dismiss) private var dismiss
    @State private var player: AVPlayer?

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text(name).lineLimit(1)
                Spacer()
                Button("Done") { dismiss() }.keyboardShortcut(.cancelAction)
            }
            .padding()
            VideoPlayer(player: player)
                .frame(minWidth: 320, idealWidth: 720, minHeight: 240, idealHeight: 480)
        }
        .onAppear {
            Speaker.prepare()
            player = AVPlayer(url: url)
            player?.play()
        }
        .onDisappear { player?.pause() }
    }
}
