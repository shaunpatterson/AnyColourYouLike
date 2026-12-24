import AnyColourCore
import SwiftUI

/// Says for a moment what a tap has undone or redone, aloud too with VoiceOver.
struct UndoNoteView: View {
    let model: AppModel
    let controller: CanvasController

    var shownFor = Duration.seconds(1.6)

    var body: some View {
        ZStack {
            if let note = controller.undoNote {
                let text = Self.text(note, visible: model.visibleRect)
                Text(text)
                    .font(.headline)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(.regularMaterial, in: Capsule())
                    .accessibilityIdentifier("undoNote")
                    .transition(.opacity)
                    .task(id: note.id) {
                        AccessibilityNotification.Announcement(text).post()
                        try? await Task.sleep(for: shownFor)
                        // Another tap has a note of its own.
                        if !Task.isCancelled { controller.undoNote = nil }
                    }
            }
        }
        .animation(.easeOut(duration: 0.2), value: controller.undoNote == nil)
        .padding(8)
        // The next tap may land on it.
        .allowsHitTesting(false)
    }

    /// Without a word about it, a change out of sight looks as if nothing had happened.
    static func text(_ note: UndoNote, visible: Rect?) -> String {
        guard let area = note.area, let visible, !visible.intersects(area) else { return note.text }
        return "\(note.text) (Out of View)"
    }
}
