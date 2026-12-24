import SwiftUI

/// Shows what is going on over the window, with a way to stop it, and what there is to say afterwards. The board stays
/// in use meanwhile.
struct LongTaskPresentation: ViewModifier {
    let tasks: [LongTask]

    func body(content: Content) -> some View {
        content.overlay(alignment: .bottom) {
            VStack {
                ForEach(tasks.indices, id: \.self) { i in LongTaskCard(task: tasks[i]) }
            }
            .padding(.bottom, 72)
        }
    }
}

private struct LongTaskCard: View {
    @Bindable var task: LongTask

    var body: some View {
        // Always there, to hold the alert.
        VStack {
            if task.isShown, let title = task.title {
                LongTaskProgress(task: task, title: title)
                    .padding()
                    .frame(maxWidth: 360)
                    .glassEffect(in: .rect(cornerRadius: 20))
                    .transition(.opacity)
                    .accessibilityIdentifier("longTask")
            }
        }
        .animation(.default, value: task.isShown)
        .alert(
            task.notice?.title ?? "",
            isPresented: Binding(get: { task.notice != nil }, set: { if !$0 { task.notice = nil } })
        ) {
            Button("OK") {}
        } message: {
            Text(task.notice?.message ?? "")
        }
    }
}

/// A bar and Cancel, for the window and for sheets.
struct LongTaskProgress: View {
    let task: LongTask
    let title: String

    var body: some View {
        HStack(spacing: 16) {
            ProgressView(value: task.fraction) { Text(title) }
            Button("Cancel", role: .cancel) { task.cancel() }
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
                .accessibilityIdentifier("cancelTask")
        }
    }
}
