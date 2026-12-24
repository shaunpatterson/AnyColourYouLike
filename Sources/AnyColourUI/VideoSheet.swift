import AVKit
import SwiftUI

/// A video in the system's player. It carries on where the card was, and the card carries on where it ends.
struct VideoSheet: View {
    let name: String
    let player: AVPlayer
    @Environment(\.dismiss) private var dismiss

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
    }
}
