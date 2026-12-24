import AnyColourCore
import SwiftUI

/// The menu bar's copy of the controls on a playing card. With nothing playing, it plays the selected card.
struct PlaybackItems: MenuContent {
    let model: AppModel

    var entries: [MenuEntry] {
        let selected = model.selectedMedia
        MenuCommand("Play or Pause") {
            if let playback = model.playback {
                playback.toggle()
            } else {
                model.controller?.activatedItem = selected?.id
            }
        }
        .disabled(model.playback == nil && selected == nil)
        MenuSection {
            MenuCommand("Mute or Unmute") { model.playback?.engine.isMuted.toggle() }
            MenuCommand("Open Full Player") { model.playback?.expanded = true }.disabled(model.playback?.film == nil)
            MenuCommand("Close Player") { model.stopPlayback() }
        }
        .disabled(model.playback == nil)
    }
}

/// While presenting, a tap points instead of picking, so each voice note and video gets a button.
struct PresentedPlayButtons: View {
    let model: AppModel
    let controller: CanvasController

    private static let side = max(56, HitTarget.side)

    var body: some View {
        ForEach(model.presentedMedia) { item in
            let middle = controller.viewport.toView(item.frame.center)
            if case .file(let card) = item.content {
                Button("Play \(card.name)", systemImage: "play.circle.fill") {
                    Task { _ = await model.play(card, item: item.id) }
                }
                .labelStyle(.iconOnly)
                .font(.system(size: Self.side))
                .foregroundStyle(.white, .black.opacity(0.55))
                .buttonStyle(.plain)
                .frame(width: Self.side, height: Self.side)
                .contentShape(.circle)
                .position(x: middle.x, y: middle.y)
            }
        }
    }
}
