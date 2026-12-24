import AnyColourCore
import SwiftUI

/// Taking words from a PDF page, and going back to where a note is from.
struct PassageItems: MenuContent {
    let model: AppModel

    var entries: [MenuEntry] {
        let controller = model.controller
        let canMark = controller?.passage != nil && controller?.isReading == false
        SubMenu("PDF Text", systemImage: "text.viewfinder") {
            SelectTextItem(model: model)
            MenuCommand(controller?.isPassageHighlighted == true ? "Remove Highlight" : "Highlight Passage") {
                controller?.highlightPassage()
            }
            .named("PDF Text: Highlight Passage or Remove Highlight")
            .disabled(!canMark)
            MenuCommand("Make Note from Passage") { controller?.makeNoteFromPassage() }
                .disabled(!canMark)
            MenuCommand("Go to Source") { if let note = model.editor?.selection.first { model.goToSource(of: note) } }
                .disabled(model.sourceInHand == nil)
                .accessibilityIdentifier("goToSource")
        }
    }
}

/// Starts and stops picking words on a page.
struct SelectTextItem: MenuContent {
    let model: AppModel

    var entries: [MenuEntry] {
        MenuCommand("Select Text", systemImage: "text.viewfinder") { model.togglePickingWords() }
            .ticked(model.controller?.isPickingWords == true)
            .disabled(!model.canPickWords)
            .accessibilityIdentifier("selectText")
    }
}

/// The same for what is selected, on the bar beside it.
struct PassageButtons: View {
    let model: AppModel

    var body: some View {
        if model.canPickWords {
            Button("Select Text", systemImage: "text.viewfinder") { model.togglePickingWords() }
                .accessibilityIdentifier("quickSelectText")
        }
        if let note = model.editor?.selection.first, model.sourceInHand != nil {
            Button("Go to Source", systemImage: "arrow.uturn.backward.square") { model.goToSource(of: note) }
                .accessibilityIdentifier("quickSource")
        }
    }
}
