import AnyColourCore
import SwiftUI

/// Drawing choices that belong to the person, not to a board.
enum DrawingSettings {
    static let pencilDrawsKey = "pencilDraws"
    static let fingerDrawsKey = "fingerDraws"
    static let oneFingerScrollsKey = "oneFingerScrolls"
    static let tapsUndoKey = "tapsUndo"
    static let writingHandKey = "writingHand"

    #if os(iOS)
        /// Until the person chooses: what they chose in the Settings app under Apple Pencil.
        @MainActor static var fingerDrawsAtFirst: Bool { !UIPencilInteraction.prefersPencilOnlyDrawing }
        /// Where controls go until the person chooses.
        static let handAtFirst: WritingHand? = .right

        /// The first time the Pencil is used, one finger stops scrolling, as it might be part of a hand.
        /// A choice already made stays.
        static func notePencilUse(in defaults: UserDefaults) {
            guard defaults.object(forKey: oneFingerScrollsKey) == nil else { return }
            defaults.set(false, forKey: oneFingerScrollsKey)
        }
    #else
        @MainActor static var fingerDrawsAtFirst: Bool { true }
        /// Nobody rests a hand on a Mac's screen.
        static let handAtFirst: WritingHand? = nil
    #endif
}

/// How touch and the Pencil behave. Part of the inspector's Drawing section on iPad.
struct TouchSettingsRows: View {
    @Binding var fingerDraws: Bool
    @AppStorage(DrawingSettings.pencilDrawsKey) private var pencilDraws = true
    @AppStorage(DrawingSettings.oneFingerScrollsKey) private var oneFingerScrolls = true
    @AppStorage(DrawingSettings.tapsUndoKey) private var tapsUndo = true
    @AppStorage(DrawingSettings.writingHandKey) private var hand = WritingHand.right

    var body: some View {
        Toggle(isOn: $pencilDraws) {
            Text("Always Draw with Apple Pencil")
            Text("The Pencil draws while Select or Pan is chosen. Fingers still select and move.")
        }
        .accessibilityIdentifier("pencilDraws")
        Toggle("Draw with Finger", isOn: $fingerDraws)
            .accessibilityIdentifier("fingerDraws")
        Toggle(isOn: $oneFingerScrolls) {
            Text("Scroll with One Finger")
            Text(
                """
                While Draw is chosen and fingers do not draw. Turns off when you first use Apple Pencil, so that a \
                resting hand does not move the board. Two fingers always scroll.
                """)
        }
        .disabled(fingerDraws)
        .accessibilityIdentifier("oneFingerScrolls")
        Toggle(isOn: $tapsUndo) {
            Text("Tap to Undo and Redo")
            Text("Tap with two fingers to undo, and with three to redo.")
        }
        .accessibilityIdentifier("tapsUndo")
        Picker(selection: $hand) {
            Text("Left").tag(WritingHand.left)
            Text("Right").tag(WritingHand.right)
        } label: {
            Text("Writing Hand")
            Text("Controls over the canvas move to the other side.")
        }
        .accessibilityIdentifier("writingHand")
    }
}
