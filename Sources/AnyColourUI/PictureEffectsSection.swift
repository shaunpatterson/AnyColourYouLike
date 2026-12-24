import AnyColourCanvas
import AnyColourCore
import SwiftUI

/// Colour adjustments, rotation, background removal and text recognition for the selected picture.
struct PictureEffectsSection: View {
    let model: AppModel
    let editor: Editor
    let item: Item
    @State private var brightness = 0.0
    @State private var contrast = 1.0
    @State private var saturation = 1.0
    @State private var working = false

    private var unchanged: Bool { brightness == 0 && contrast == 1 && saturation == 1 }

    var body: some View {
        Section("Adjust Picture") {
            Group {
                Button("Add Its Text to Board") {
                    working = true
                    Task {
                        await model.addTextFromPicture()
                        working = false
                    }
                }
                .accessibilityIdentifier("textFromPicture")
                slider("Brightness", $brightness, in: -0.5...0.5)
                slider("Contrast", $contrast, in: 0.5...1.5)
                slider("Saturation", $saturation, in: 0...2)
                Button("Apply Adjustments") {
                    apply(.adjust(brightness: brightness, contrast: contrast, saturation: saturation))
                }
                .disabled(unchanged)
                Button("Black and White") { apply(.blackAndWhite) }
                Button("Sepia") { apply(.sepia) }
                Button("Invert Colors") { apply(.invert) }
                Button("Rotate 90°") { apply(.rotate) }
                Button("Remove Background") { apply(.removeBackground) }
            }
            .disabled(working || !editor.board.isEditable(item))
            Button("Copy Text from Picture") { run { await model.copyText(fromPicture: item.id) } }
                .disabled(working)
            if working { ProgressView().accessibilityLabel("Working on the picture") }
        }
        .id(item.id)
    }

    private func slider(_ title: String, _ value: Binding<Double>, in range: ClosedRange<Double>) -> some View {
        ValueSlider(title: title, text: ValueSlider.percent(value.wrappedValue), value: value, range: range)
    }

    private func apply(_ effect: PictureEffect) {
        run {
            await model.apply(effect, to: item.id)
            (brightness, contrast, saturation) = (0, 1, 1)
        }
    }

    /// One thing at a time: each change starts from the pixels the last one made.
    private func run(_ action: @escaping () async -> Void) {
        working = true
        Task {
            await action()
            working = false
        }
    }
}
