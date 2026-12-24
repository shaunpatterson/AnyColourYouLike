import AnyColourCanvas
import AnyColourCore
import SwiftUI

/// A shape to press, at the size used throughout the shape library.
struct ShapeButton: View {
    let name: String
    let shape: AnyColourCore.Shape
    let action: () -> Void

    static let side = 44.0

    init(_ entry: ShapeLibrary.Entry, action: @escaping () -> Void) {
        let frame = Rect(x: 0, y: 0, width: Self.side, height: Self.side)
        self.init(name: entry.name, shape: ShapeLibrary.shape(entry, frame: frame), action: action)
    }

    init(name: String, shape: AnyColourCore.Shape, action: @escaping () -> Void) {
        (self.name, self.shape, self.action) = (name, shape, action)
    }

    var body: some View {
        Button(action: action) {
            Path(shape.cgPath)
                .fill(.tint)
                .frame(width: Self.side, height: Self.side)
                // A thin shape is as easy to press as a solid one.
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .help(name)
        .accessibilityLabel(name)
    }
}

/// Describing a shape in words, at the top of the shape library.
struct ShapeDescriptionView: View {
    let model: AppModel
    let describer: ShapeDescriber
    let done: () -> Void
    @State private var text = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                TextField("Describe a shape", text: $text)
                    .textFieldStyle(.roundedBorder)
                    .onSubmit { describer.find(text) }
                    .accessibilityIdentifier("describeShape")
                Button("Find") { describer.find(text) }
                    .disabled(text.allSatisfy(\.isWhitespace))
                    .accessibilityIdentifier("findShape")
            }
            if !describer.asked.isEmpty { results }
        }
        .onDisappear { describer.cancel() }
    }

    @ViewBuilder private var results: some View {
        if describer.matches.isEmpty {
            Text("Nothing in the library matches “\(describer.asked)”.").foregroundStyle(.secondary)
        } else {
            Text("From the library").font(.headline)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 64))], spacing: 12) {
                ForEach(describer.matches) { entry in
                    ShapeButton(entry) {
                        model.insert(entry)
                        done()
                    }
                }
            }
        }
        if let reason = describer.model.unavailableReason {
            Text("New shapes cannot be drawn. \(reason)").font(.callout).foregroundStyle(.secondary)
        } else {
            drawing
        }
        Divider()
    }

    @ViewBuilder private var drawing: some View {
        if describer.isDrawing {
            HStack {
                ProgressView().controlSize(.small)
                Text("Drawing…")
                Button("Stop") { describer.cancel() }
            }
        } else {
            if let drawn = describer.drawing {
                HStack(spacing: 16) {
                    let box = Rect(x: 0, y: 0, width: ShapeButton.side, height: ShapeButton.side)
                    ShapeButton(name: "Add Drawn Shape: \(describer.asked)", shape: drawn.shape(in: box)) {
                        model.insert(drawn)
                        done()
                    }
                    .accessibilityIdentifier("drawnShape")
                    Text("A rough sketch, drawn on this device. Press it to add it.")
                        .font(.callout).foregroundStyle(.secondary)
                }
            }
            if let message = describer.message { Text(message).foregroundStyle(.red) }
            Button(describer.drawing == nil ? "Draw a New Shape" : "Draw Again") { describer.draw() }
                .accessibilityIdentifier("drawShape")
        }
    }
}
