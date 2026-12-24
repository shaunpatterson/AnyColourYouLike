import AnyColourCore
import SwiftUI

/// Search within the open board, typed or handwritten, stepping through matches.
struct FindBar: View {
    let model: AppModel
    let editor: Editor
    let close: () -> Void
    @State private var query = ""
    /// The match last shown.
    @State private var shown: UUID?
    @State private var reading = false
    @FocusState private var focused: Bool

    private var matches: [Item] { model.find(query) }

    private var count: String {
        let found = matches
        if query.isEmpty { return "" }
        if found.isEmpty { return reading ? "Reading handwriting…" : "No matches" }
        return "\((found.firstIndex { $0.id == shown } ?? 0) + 1) of \(found.count)"
    }

    var body: some View {
        HStack {
            TextField("Find on this board", text: $query)
                .textFieldStyle(.roundedBorder)
                .focused($focused)
                .frame(maxWidth: 240)
                .onSubmit { step(1) }
                .onChange(of: query) {
                    shown = nil
                    step(0)
                }
                .accessibilityIdentifier("findField")
            Text(count)
                .monospacedDigit()
                .accessibilityIdentifier("findCount")
            Button("Previous Match", systemImage: "chevron.up") { step(-1) }
            Button("Next Match", systemImage: "chevron.down") { step(1) }
            Button("Close Find", systemImage: "xmark", action: close).keyboardShortcut(.cancelAction)
        }
        .buttonStyle(IconButtonStyle())
        .padding(8)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 10))
        .padding(8)
        .onAppear { focused = true }
        .task(id: [ObjectIdentifier(editor).hashValue, editor.revision]) {
            reading = true
            await model.readHandwriting()
            guard !Task.isCancelled else { return }
            reading = false
            // The first match may only be known now that the writing has been read.
            if shown == nil { step(0) }
        }
    }

    /// Shows the match `offset` places from the one shown, or else the first.
    private func step(_ offset: Int) {
        let found = matches
        guard !found.isEmpty else { return }
        let next = found.firstIndex { $0.id == shown }.map { $0 + offset } ?? 0
        let item = found[(next + found.count) % found.count]
        shown = item.id
        model.reveal(item)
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
                if model.editor?.board.hasCovers == true {
                    Button("Reveal Next", systemImage: "eye") { model.revealNextCover() }
                        .keyboardShortcut(.space, modifiers: [])
                        .disabled(model.nextCover == nil)
                }
                Button("Next Scene", systemImage: "chevron.right") { model.present(index + 1) }
                    .keyboardShortcut(.rightArrow, modifiers: [])
                    .disabled(index == scenes.count - 1)
                Button("End Presentation", systemImage: "xmark") { model.endPresentation() }
                    .keyboardShortcut(.cancelAction)
                    .accessibilityIdentifier("endPresentation")
            }
            .buttonStyle(IconButtonStyle())
            .padding(.horizontal, 12)
            .padding(.vertical, 4)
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
                        .padding(.horizontal, 12)
                        .hitTarget()
                }
                .buttonStyle(.plain)
                .background(.regularMaterial, in: Capsule())
                .padding(8)
                .accessibilityHint("Stops the timer")
                .accessibilityIdentifier("timer")
            }
        }
    }
}
