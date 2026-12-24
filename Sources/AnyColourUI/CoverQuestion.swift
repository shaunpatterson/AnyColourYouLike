import AnyColourCanvas
import AnyColourCore
import SwiftUI

/// Asks what a file should show of a board that has covers.
@MainActor
@Observable
final class CoverQuestion {
    private(set) var isAsking = false
    @ObservationIgnored private var answer: CheckedContinuation<CoverChoice?, Never>?

    /// `nil` when the person would rather not have the file.
    func ask() async -> CoverChoice? {
        // One file at a time: whoever asked first is told to give up.
        reply(nil)
        isAsking = true
        return await withCheckedContinuation { answer = $0 }
    }

    /// The same for `board`, without asking when there is nothing to ask.
    func choice(for board: Board) async -> CoverChoice? { board.hasCovers ? await ask() : .covered }

    func reply(_ choice: CoverChoice?) {
        isAsking = false
        answer?.resume(returning: choice)
        answer = nil
    }
}

struct CoverQuestionPresentation: ViewModifier {
    let question: CoverQuestion

    func body(content: Content) -> some View {
        content.confirmationDialog(
            "This Board Has Covers",
            isPresented: Binding(get: { question.isAsking }, set: { if !$0 { question.reply(nil) } }),
            titleVisibility: .visible
        ) {
            Button("Keep Covered") { question.reply(.covered) }
            Button("Reveal Everything") { question.reply(.revealed) }
            Button("Cancel", role: .cancel) { question.reply(nil) }
        } message: {
            Text("Covered, the file holds nothing of what is under the covers.")
        }
    }
}
