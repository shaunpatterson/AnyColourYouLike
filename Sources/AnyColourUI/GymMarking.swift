import AnyColourCore
import SwiftUI

/// "I think you wrote…": the reading, with every word open to correction.
struct GymMarking: View {
    @Bindable var session: GymSession

    private var changed: Bool { session.lines.contains { $0.words.map(\.text) != $0.read } }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text("I think you wrote").font(.title2.bold())
                ForEach($session.lines) { $line in LineMarking(line: $line) }
                Text("Tap a word that is wrong. If words are missing or run together, edit the line.")
                    .font(.callout).foregroundStyle(.secondary)
                HStack {
                    Button("Write Again") { session.writeFreely() }
                    Spacer()
                    Button(changed ? "Save Corrections" : "All Correct") { Task { await session.save() } }
                        .buttonStyle(.borderedProminent)
                        .disabled(session.busy)
                        .accessibilityIdentifier("gymSave")
                }
                .controlSize(.large)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

private struct LineMarking: View {
    @Binding var line: GymSession.Line
    @State private var editing = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if editing {
                TextField("What this line says", text: $line.text)
                    .textFieldStyle(.roundedBorder)
                    .font(.title3)
                    .onSubmit { editing = false }
                    .accessibilityIdentifier("gymLine")
            } else {
                FlowLayout(spacing: 8) {
                    ForEach(line.words.indices, id: \.self) { index in
                        WordMarking(
                            word: $line.words[index],
                            changed: !line.read.indices.contains(index) || line.read[index] != line.words[index].text)
                    }
                }
            }
            Button(editing ? "Done Editing" : "Edit Line") { editing.toggle() }
                .font(.callout)
                .accessibilityIdentifier("gymEditLine")
        }
    }
}

/// One word; tapping it offers the other readings and a field to type the right one.
private struct WordMarking: View {
    @Binding var word: ReadWord
    let changed: Bool
    @State private var correcting = false
    @State private var typed = ""

    var body: some View {
        Button {
            typed = word.text
            correcting = true
        } label: {
            HStack(spacing: 4) {
                Text(word.text.isEmpty ? "removed" : word.text)
                    .strikethrough(word.text.isEmpty)
                if changed { Image(systemName: "checkmark.circle.fill").imageScale(.small) }
            }
            .font(.title2)
            .padding(.horizontal, 14)
            .frame(minHeight: 44)
            .background(changed ? AnyShapeStyle(.tint.opacity(0.2)) : AnyShapeStyle(.quaternary), in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(word.text)
        .accessibilityHint(changed ? "Corrected" : "Corrects this word")
        .accessibilityIdentifier("gymWord")
        .popover(isPresented: $correcting) {
            // The field and its button come first: the keyboard may leave no room for the rest.
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    Text("It should say").font(.headline)
                    HStack {
                        TextField("Type the word", text: $typed)
                            .textFieldStyle(.roundedBorder)
                            .autocorrectionDisabled()
                            .onSubmit { correct(to: typed) }
                            .accessibilityIdentifier("gymCorrection")
                        Button("Use") { correct(to: typed) }
                            .buttonStyle(.borderedProminent)
                            .accessibilityIdentifier("gymUse")
                    }
                    ForEach(word.alternatives, id: \.self) { other in
                        Button(other) { correct(to: other) }.hitTarget()
                    }
                    Button("Not a Word", role: .destructive) { correct(to: "") }.hitTarget()
                }
                .padding()
            }
            .frame(minWidth: 300)
            .presentationCompactAdaptation(.popover)
        }
    }

    private func correct(to entry: String) {
        let text = entry.trimmingCharacters(in: .whitespacesAndNewlines)
        if text != word.text {
            word = ReadWord(
                text: text, alternatives: ([word.text] + word.alternatives).filter { $0 != text && !$0.isEmpty },
                personal: false)
        }
        correcting = false
    }
}

/// Lays views out like words on a page.
struct FlowLayout: Layout {
    var spacing: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache _: inout ()) -> CGSize {
        let places = arrange(subviews, width: proposal.width ?? .infinity)
        return CGSize(width: places.map(\.maxX).max() ?? 0, height: places.map(\.maxY).max() ?? 0)
    }

    func placeSubviews(in bounds: CGRect, proposal _: ProposedViewSize, subviews: Subviews, cache _: inout ()) {
        for (view, place) in zip(subviews, arrange(subviews, width: bounds.width)) {
            view.place(
                at: CGPoint(x: bounds.minX + place.minX, y: bounds.minY + place.minY),
                proposal: ProposedViewSize(place.size))
        }
    }

    private func arrange(_ subviews: Subviews, width: CGFloat) -> [CGRect] {
        var (x, y, rowHeight) = (CGFloat.zero, CGFloat.zero, CGFloat.zero)
        return subviews.map { view in
            let size = view.sizeThatFits(ProposedViewSize(width: width, height: nil))
            if x > 0, x + size.width > width { (x, y, rowHeight) = (0, y + rowHeight + spacing, 0) }
            defer {
                x += size.width + spacing
                rowHeight = max(rowHeight, size.height)
            }
            return CGRect(origin: CGPoint(x: x, y: y), size: size)
        }
    }
}
