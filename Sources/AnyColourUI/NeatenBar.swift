import AnyColourCore
import SwiftUI

/// Starts neatening the selected handwriting. In the inspector and in the Edit menu.
struct NeatenButton: MenuContent {
    let controller: CanvasController?

    var entries: [MenuEntry] {
        MenuCommand("Neaten Handwriting…") { controller?.beginNeatening() }
            .disabled(controller?.canNeaten != true)
            .accessibilityIdentifier("neatenHandwriting")
    }
}

/// How much to neaten the selected handwriting, which changes on the board as the slider moves.
struct NeatenBar: View {
    let controller: CanvasController

    private static let width = 280.0
    private static let corner = 16.0

    var body: some View {
        if let preview = controller.neatening {
            VStack(alignment: .leading, spacing: 12) {
                Text("Neaten Handwriting").font(.headline).accessibilityAddTraits(.isHeader)
                if preview.foundWriting {
                    ValueSlider(
                        title: "Strength", text: ValueSlider.percent(preview.strength),
                        value: Binding(get: { preview.strength }, set: { controller.neaten(by: $0) }), range: 0...1
                    )
                    .accessibilityIdentifier("neatenStrength")
                } else {
                    Text("No handwriting was found in the selection.")
                }
                HStack {
                    Spacer()
                    if preview.foundWriting {
                        Button("Cancel", role: .cancel) { controller.cancelNeatening() }
                            .keyboardShortcut(.cancelAction)
                    }
                    Button(preview.foundWriting ? "Done" : "OK") { controller.finishNeatening() }
                        .keyboardShortcut(.defaultAction)
                        .buttonStyle(.borderedProminent)
                        .accessibilityIdentifier("neatenDone")
                }
                #if os(iOS)
                    .controlSize(.large)
                #endif
            }
            .padding()
            .frame(width: Self.width)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: Self.corner))
            .padding(.bottom, 16)
            .accessibilityElement(children: .contain)
            .onChange(of: controller.editor.revision) { controller.checkNeatening() }
        }
    }
}
