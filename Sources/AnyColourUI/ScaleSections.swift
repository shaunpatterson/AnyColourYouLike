import AnyColourCore
import SwiftUI

/// What the lengths on the board stand for.
struct ScaleSettings: View {
    let editor: Editor

    private static let ratios = [1.0, 2, 5, 10, 20, 25, 50, 100, 200, 500, 1_000]

    private var ratios: [Double] {
        guard let ratio = editor.board.scale?.ratio, !Self.ratios.contains(ratio) else { return Self.ratios }
        return (Self.ratios + [ratio]).sorted()
    }

    var body: some View {
        let scale = editor.board.scale
        SharedPicker("Units", .one(scale?.unit), options: [nil] + BoardScale.Unit.allCases) { unit in
            unit.map { "\($0.rawValue.capitalized) (\($0.symbol))" } ?? "None"
        } set: { unit in
            editor.setScale(unit.map { BoardScale(unit: $0, ratio: scale?.ratio ?? 1) })
        }
        .accessibilityIdentifier("boardUnits")
        if let scale {
            SharedPicker("Scale", .one(scale.ratio), options: ratios) { ratio in
                ratio == 1 ? "Full Size" : "1:\(ratio.formatted())"
            } set: { ratio in
                editor.setScale(BoardScale(unit: scale.unit, ratio: ratio))
            }
            .accessibilityIdentifier("boardScale")
            Text("Lines of the paper: \(scale.text(editor.board.gridSpacing)) apart")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }
}

/// Sizes to type, for what is selected.
struct SizeSection: View {
    let editor: Editor
    let items: [Item]
    @State private var keepsProportions = false

    private var scale: BoardScale { editor.board.scale ?? BoardScale(unit: .points) }

    private var line: (id: UUID, line: Connector)? {
        guard items.count == 1, case .connector(let line) = items[0].content else { return nil }
        return (items[0].id, line)
    }

    var body: some View {
        Section("Size") {
            if let (id, line) = line {
                Group {
                    if let ground = editor.board.ground(under: line) {
                        GroundField(line: line, ground: ground) { editor.setLine(id, length: $0, angle: nil) }
                    } else {
                        LengthField(
                            title: "Length", length: line.start.point.distance(to: line.end.point), scale: scale
                        ) {
                            editor.setLine(id, length: $0, angle: nil)
                        }
                    }
                    AngleField(angle: line.angle) { editor.setLine(id, length: nil, angle: $0) }
                }
                .disabled(line.end.item != nil)
                SharedToggle("Show Length", .one(line.showsLength == true)) { on in
                    editor.setLineStyle { $0.showsLength = on ? true : nil }
                }
                .accessibilityIdentifier("showLength")
            } else if let box = items.count == 1 ? items[0].frame : editor.selectionFrame {
                LengthField(title: "Width", length: box.width, scale: scale) {
                    editor.setSelectionSize(width: $0, height: nil, keepingProportions: keepsProportions)
                }
                LengthField(title: "Height", length: box.height, scale: scale) {
                    editor.setSelectionSize(width: nil, height: $0, keepingProportions: keepsProportions)
                }
                Toggle("Keep Proportions", isOn: $keepsProportions)
            }
        }
    }
}

/// A length to type in any unit: "12", "3.5 cm" or "8 ft 2 in". Words that are no length change nothing.
struct LengthField: View {
    let title: String
    let length: Double
    let scale: BoardScale
    let set: (Double) -> Void

    var body: some View {
        MeasureField(title: title, value: scale.text(length)) { typed in
            if let next = scale.length(typed) { set(next) }
        }
    }
}

/// The length of a line as it is on the map under it.
private struct GroundField: View {
    let line: Connector
    let ground: Ground
    let set: (Double) -> Void

    var body: some View {
        MeasureField(title: "Length", value: ground.text(along: [line.start.point, line.end.point])) { typed in
            if let read = BoardScale.meters(typed, in: ground.unit),
                let length = ground.boardLength(of: read.meters, from: line.start.point, to: line.end.point)
            {
                set(length)
            }
        }
    }
}

struct AngleField: View {
    var title = "Angle"
    let angle: Double
    let set: (Double) -> Void

    var body: some View {
        MeasureField(title: title, value: angle.formatted(.number.precision(.fractionLength(0...1))) + "°") { typed in
            if let next = try? Double(typed.replacing("°", with: ""), format: .number) { set(next) }
        }
    }
}

/// Takes effect with Return, or when attention moves elsewhere.
private struct MeasureField: View {
    let title: String
    let value: String
    let commit: (String) -> Void
    @State private var typed = ""
    /// All of it at first. A touch puts the caret at either end, where a new number would join the old one.
    @State private var selection: TextSelection?
    @FocusState private var focused: Bool

    var body: some View {
        LabeledContent(title) {
            TextField(title, text: $typed, selection: $selection)
                .labelsHidden()
                .multilineTextAlignment(.trailing)
                .monospacedDigit()
                .autocorrectionDisabled()
                .focused($focused)
                .onSubmit(finish)
                .accessibilityLabel(title)
                .accessibilityIdentifier("size-\(title)")
        }
        .onChange(of: focused) {
            if focused { selection = TextSelection(range: typed.startIndex..<typed.endIndex) } else { finish() }
        }
        // Also while typing: it changes because of what was typed, which now reads differently.
        .onChange(of: value, initial: true) { typed = value }
    }

    private func finish() {
        guard typed != value else { return }
        let entry = typed
        // Nonsense goes. A length that is taken changes the value, which then shows.
        typed = value
        commit(entry)
    }
}

/// The size of what is being drawn, resized or turned, beside the top of the canvas where no hand is.
struct MeasurementChip: View {
    let controller: CanvasController

    var body: some View {
        if let text = controller.measurement {
            Text(text)
                .monospacedDigit()
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(.regularMaterial, in: Capsule())
                .padding(8)
                .allowsHitTesting(false)
                .accessibilityIdentifier("measurement")
        }
    }
}
