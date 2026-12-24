import AnyColourCore
import SwiftUI

/// A switch for a setting of everything selected. A second line says so when the items differ.
struct SharedToggle: View {
    let title: String
    let state: Shared<Bool>
    let set: (Bool) -> Void

    init(_ title: String, _ state: Shared<Bool>, set: @escaping (Bool) -> Void) {
        (self.title, self.state, self.set) = (title, state, set)
    }

    var body: some View {
        Toggle(isOn: Binding(get: { state.value ?? false }, set: { set($0) })) {
            Text(title)
            if state == .mixed { Text("Mixed") }
        }
    }
}

/// A menu showing the present choice, or "Mixed" when the selected items differ.
struct SharedPicker<Value: Equatable>: View {
    private static var mixed: Int { -1 }

    let title: String
    let state: Shared<Value>
    let options: [Value]
    let name: (Value) -> String
    let set: (Value) -> Void

    init(
        _ title: String, _ state: Shared<Value>, options: [Value], name: @escaping (Value) -> String,
        set: @escaping (Value) -> Void
    ) {
        (self.title, self.state, self.name, self.set) = (title, state, name, set)
        // A value from another app or version is still shown, though it is not on offer.
        if let value = state.value, !options.contains(value) {
            self.options = [value] + options
        } else {
            self.options = options
        }
    }

    var body: some View {
        Picker(title, selection: Binding(get: { selected }, set: { choose($0) })) {
            if state.value == nil { Text("Mixed").tag(Self.mixed) }
            ForEach(options.indices, id: \.self) { i in Text(name(options[i])).tag(i) }
        }
    }

    private var selected: Int { state.value.flatMap { options.firstIndex(of: $0) } ?? Self.mixed }

    private func choose(_ index: Int) {
        if options.indices.contains(index) { set(options[index]) }
    }
}

/// A stepper beside the number it changes. Each step is relative, so mixed items keep their differences.
struct SharedStepper: View {
    let title: String
    let state: Shared<Double>
    let range: ClosedRange<Double>
    let unit: String
    let step: (Double) -> Void

    init(
        _ title: String, _ state: Shared<Double>, in range: ClosedRange<Double>, unit: String,
        step: @escaping (Double) -> Void
    ) {
        (self.title, self.state, self.range, self.unit, self.step) = (title, state, range, unit, step)
    }

    private var text: String {
        guard let value = state.value else { return "Mixed" }
        return value.formatted(.number.precision(.fractionLength(0...1))) + unit
    }

    var body: some View {
        Stepper {
            LabeledContent(title) { Text(text).monospacedDigit() }
        } onIncrement: {
            if state.value ?? range.lowerBound < range.upperBound { step(1) }
        } onDecrement: {
            if state.value ?? range.upperBound > range.lowerBound { step(-1) }
        }
        .accessibilityLabel(title)
        .accessibilityValue(text)
    }
}

/// A slider with its name and value above it: on iPad a slider shows neither by itself.
struct ValueSlider: View {
    let title: String
    let text: String
    @Binding var value: Double
    let range: ClosedRange<Double>
    var onEditing: (Bool) -> Void = { _ in }

    var body: some View {
        VStack(alignment: .leading) {
            LabeledContent(title) { Text(text).monospacedDigit() }
                .accessibilityHidden(true)
            Slider(value: $value, in: range) {
                Text(title)
            } onEditingChanged: {
                onEditing($0)
            }
            .labelsHidden()
            .accessibilityValue(text)
        }
    }

    static func percent(_ value: Double) -> String { value.formatted(.percent.precision(.fractionLength(0))) }
}

/// The palette and a colour well, showing which colour is in use.
struct ColorSwatches: View {
    static let palette: [(name: String, color: RGBA)] = [
        ("Black", .black), ("White", .white), ("Gray", .gray), ("Red", .red), ("Orange", .orange),
        ("Yellow", .yellow), ("Green", .green), ("Blue", .blue), ("Purple", .purple),
    ]

    let title: String
    let state: Shared<RGBA?>
    /// Off where opacity has a slider of its own, so that there are not two.
    var hasOpacity = true
    let set: (RGBA) -> Void

    init(_ title: String, _ state: Shared<RGBA?>, set: @escaping (RGBA) -> Void) {
        (self.title, self.state, self.set) = (title, state, set)
    }

    private var current: RGBA? { state.value.flatMap(\.self) }

    func withoutOpacity() -> Self {
        var copy = self
        copy.hasOpacity = false
        return copy
    }

    /// The colour in words.
    static func name(of state: Shared<RGBA?>) -> String {
        guard let value = state.value else { return "Mixed" }
        guard let color = value else { return "None" }
        return palette.first { $0.color == color }?.name ?? "Custom"
    }

    var body: some View {
        VStack(alignment: .leading) {
            LabeledContent(title) { Text(Self.name(of: state)) }
            LazyVGrid(columns: [GridItem(.adaptive(minimum: HitTarget.side))]) {
                ForEach(Self.palette, id: \.name) { name, color in swatch(name, color) }
                // Clear, not a made-up colour, when there is no one colour to show.
                ColorPicker(
                    "Custom \(title)",
                    selection: Binding(get: { current?.color ?? .clear }, set: { set(RGBA($0)) }),
                    supportsOpacity: hasOpacity
                )
                .labelsHidden()
                .hitTarget()
            }
        }
    }

    private func swatch(_ name: String, _ color: RGBA) -> some View {
        let chosen = current == color
        return Button {
            set(color)
        } label: {
            Circle().fill(color.color).stroke(.secondary)
                .frame(width: 24, height: 24)
                .overlay {
                    if chosen {
                        Image(systemName: "checkmark").font(.caption.bold())
                            .foregroundStyle(color.isLight ? Color.black : Color.white)
                            .accessibilityHidden(true)
                    }
                }
                .hitTarget()
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(title) \(name)")
        .accessibilityAddTraits(chosen ? .isSelected : [])
        .accessibilityIdentifier("\(title)-\(name)")
    }
}

private extension RGBA {
    /// Whether a black mark shows up better on it than a white one.
    var isLight: Bool { 0.299 * r + 0.587 * g + 0.114 * b > 0.55 }
}
