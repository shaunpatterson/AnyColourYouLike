import AnyColourCore
import SwiftUI

/// Says that what is on a new board are only examples, and takes them away.
struct ExamplesBar: View {
    let model: AppModel
    let controller: CanvasController

    /// How much of the bottom of the canvas to leave for it.
    static let room = 96.0
    private static let width = 460.0
    private static let corner = 16.0
    private static let words = "These are examples."

    private var isAsking: Bool {
        // Other bars go in the same place.
        controller.offersToClearExamples && model.presenting == nil && controller.editingItem == nil
            && controller.neatening == nil && !controller.isPickingWords && controller.tool != .room
            && controller.geometry == nil && controller.scaling == nil
    }

    var body: some View {
        if isAsking {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: HitTarget.spacing) {
                    Text(Self.words).fixedSize()
                    Spacer(minLength: HitTarget.spacing)
                    buttons.fixedSize()
                }
                VStack(alignment: .leading, spacing: HitTarget.spacing) {
                    Text(Self.words)
                    buttons
                }
            }
            .padding(12)
            .frame(maxWidth: Self.width)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: Self.corner))
            .padding(.horizontal, 8)
            .padding(.bottom, 16)
            .accessibilityElement(children: .contain)
            .onAppear {
                AccessibilityNotification.Announcement("\(Self.words) Clear Examples and Keep are below the board.")
                    .post()
            }
            .onChange(of: model.viewSize, initial: true) { model.frameNewBoard() }
        }
    }

    private var buttons: some View {
        HStack(spacing: HitTarget.spacing) {
            Button {
                controller.examples = nil
            } label: {
                Text("Keep").padding(.horizontal, 8).hitTarget()
            }
            .buttonStyle(.plain)
            .accessibilityHint("The examples stay on the board.")
            .accessibilityIdentifier("keepExamples")
            Button("Clear Examples") { controller.clearExamples() }
                .buttonStyle(.borderedProminent)
                #if os(iOS)
                    .controlSize(.large)
                #endif
                .accessibilityHint("Examples you have changed stay.")
                .accessibilityIdentifier("clearExamples")
        }
    }
}
