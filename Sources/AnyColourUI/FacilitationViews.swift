import AnyColourCore
import SwiftUI

/// Search within the open board, stepping through matches.
struct FindBar: View {
    let model: AppModel
    let editor: Editor
    let close: () -> Void
    @State private var query = ""
    @State private var index = 0
    @FocusState private var focused: Bool

    private var matches: [Item] { editor.find(query) }

    var body: some View {
        HStack {
            TextField("Find on this board", text: $query)
                .textFieldStyle(.roundedBorder)
                .focused($focused)
                .frame(maxWidth: 240)
                .onSubmit { step(1) }
                .onChange(of: query) { show(0) }
                .accessibilityIdentifier("findField")
            Text(query.isEmpty ? "" : matches.isEmpty ? "No matches" : "\(index + 1) of \(matches.count)")
                .monospacedDigit()
                .accessibilityIdentifier("findCount")
            Button("Previous Match", systemImage: "chevron.up") { step(-1) }
            Button("Next Match", systemImage: "chevron.down") { step(1) }
            Button("Close Find", systemImage: "xmark", action: close).keyboardShortcut(.cancelAction)
        }
        .labelStyle(.iconOnly)
        .padding(8)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 10))
        .padding(8)
        .onAppear { focused = true }
    }

    private func step(_ offset: Int) { show(index + offset) }

    private func show(_ next: Int) {
        let found = matches
        guard !found.isEmpty else { return }
        index = (next % found.count + found.count) % found.count
        model.reveal(found[index])
    }
}

/// The controls shown while presenting scenes.
struct PresentationBar: View {
    let model: AppModel

    var body: some View {
        if let index = model.presenting, let scenes = model.editor?.board.scenes, scenes.indices.contains(index) {
            HStack(spacing: 16) {
                Button("Previous Scene", systemImage: "chevron.left") { model.present(index - 1) }
                    .keyboardShortcut(.leftArrow, modifiers: [])
                    .disabled(index == 0)
                Text("\(scenes[index].name)  (\(index + 1)/\(scenes.count))")
                    .accessibilityIdentifier("sceneName")
                Button("Next Scene", systemImage: "chevron.right") { model.present(index + 1) }
                    .keyboardShortcut(.rightArrow, modifiers: [])
                    .disabled(index == scenes.count - 1)
                Button("End Presentation", systemImage: "xmark") { model.endPresentation() }
                    .keyboardShortcut(.cancelAction)
                    .accessibilityIdentifier("endPresentation")
            }
            .labelStyle(.iconOnly)
            .padding(12)
            .background(.regularMaterial, in: Capsule())
            .padding(.bottom, 16)
        }
    }
}

/// A countdown for timeboxing. Tap to dismiss.
struct TimerChip: View {
    let model: AppModel

    var body: some View {
        if let end = model.timerEnd {
            TimelineView(.periodic(from: .now, by: 1)) { context in
                let left = Int(end.timeIntervalSince(context.date).rounded(.up))
                Button {
                    model.stopTimer()
                } label: {
                    Text(left > 0 ? String(format: "%d:%02d", left / 60, left % 60) : "Time's up")
                        .monospacedDigit()
                        .font(.title2.bold())
                        .foregroundStyle(left > 0 ? Color.primary : Color.red)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(.regularMaterial, in: Capsule())
                .padding(8)
                .accessibilityIdentifier("timer")
            }
        }
    }
}
