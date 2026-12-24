import AnyColourCore
import SwiftUI

/// The words picked on a PDF page, and what can be done with them.
struct PassageBar: View {
    let model: AppModel
    let controller: CanvasController
    /// VoiceOver goes to the words, which it can pick without a pointer.
    @AccessibilityFocusState private var isHeard: Bool

    private static let width = 420.0
    private static let corner = 16.0

    var body: some View {
        if controller.isPickingWords {
            let passage = controller.passage
            VStack(spacing: 8) {
                words(passage)
                HStack(spacing: HitTarget.spacing) {
                    buttons.disabled(passage == nil)
                    Spacer()
                    Button {
                        controller.endPickingWords()
                    } label: {
                        Text("Done").hitTarget()
                    }
                    .keyboardShortcut(.cancelAction)
                    .accessibilityIdentifier("passageDone")
                }
                .buttonStyle(.plain)
            }
            .padding(12)
            .frame(maxWidth: Self.width)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: Self.corner))
            .padding(.horizontal, 8)
            .padding(.bottom, 16)
            .accessibilityElement(children: .contain)
            .onAppear { isHeard = true }
            .onChange(of: controller.passages?.outcome) { _, outcome in
                if let outcome { AccessibilityNotification.Announcement(outcome.words).post() }
            }
        }
    }

    private func words(_ passage: Passage?) -> some View {
        let shown = controller.passages?.outcome?.words ?? passage?.text ?? "Drag over the words you want."
        return Text(shown)
            .font(.callout)
            .foregroundStyle(passage == nil ? .secondary : .primary)
            .lineLimit(2)
            .truncationMode(.middle)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityLabel("Selected Text")
            .accessibilityValue(passage?.text ?? shown)
            .accessibilityHint("Adjust to select more words or fewer.")
            .accessibilityAdjustableAction { direction in
                controller.stepPassage(forward: direction == .increment, extending: true)
            }
            .accessibilityFocused($isHeard)
            .accessibilityIdentifier("passageWords")
    }

    @ViewBuilder private var buttons: some View {
        Group {
            Button("Copy", systemImage: "doc.on.doc") { model.copyPassage(to: GeneralPasteboard()) }
                .accessibilityIdentifier("passageCopy")
            if !controller.isReading {
                let isMarked = controller.isPassageHighlighted
                Button(isMarked ? "Remove Highlight" : "Highlight", systemImage: "highlighter") {
                    controller.highlightPassage()
                }
                .buttonStyle(IconButtonStyle(selected: isMarked))
                .accessibilityIdentifier("passageHighlight")
                Button("Make Note", systemImage: "note.text.badge.plus") { controller.makeNoteFromPassage() }
                    .accessibilityIdentifier("passageNote")
            }
        }
        .buttonStyle(IconButtonStyle())
    }
}

private extension PassageSession.Outcome {
    var words: String {
        switch self {
        case .copied: "Copied"
        case .highlighted: "Highlighted"
        case .unhighlighted: "Highlight Removed"
        case .noted: "Note Added Beside the Page"
        }
    }
}

/// Lets go of a passage that was gone to once it has been seen. A view of its own, because it looks at nothing else.
struct SpotlightWatch: View {
    let controller: CanvasController
    var shownFor = Duration.seconds(2.5)

    var body: some View {
        if let spotlight = controller.spotlight {
            Color.clear
                .frame(width: 0, height: 0)
                .accessibilityHidden(true)
                .task(id: spotlight.id) {
                    try? await Task.sleep(for: shownFor)
                    // Another passage has a time of its own.
                    if !Task.isCancelled { controller.spotlight = nil }
                }
        }
    }
}
