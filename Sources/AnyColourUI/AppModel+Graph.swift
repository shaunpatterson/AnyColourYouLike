import AnyColourCore
import Foundation

extension AppModel {
    /// What the selected handwriting says, or else the words of the first thing selected.
    func selectedWords() async -> (text: String, isWritten: Bool) {
        let strokes = selectedStrokes
        if strokes.isEmpty { return (editor?.selectedItems.first?.text ?? "", false) }
        return ((try? await writing.text(strokes)) ?? "", true)
    }

    /// Asks for a graph of the selected formulas, whether they were typed or handwritten.
    func graphSelection() async {
        guard let controller else { return }
        var (text, isWritten) = await selectedWords()
        // Another board may have been opened while the handwriting was read.
        guard self.controller === controller else { return }
        // A small 2 reads as a 2 like any other, and nobody writes the number after the letter.
        if isWritten { text = text.replacing(/([xyXY\)]) ?(\d)/) { "\($0.1)^\($0.2)" } }
        let lines = text.split(whereSeparator: \.isNewline).map(String.init)
        var formulas = lines.filter { (try? Equation($0)) != nil }
        // What was misread can be put right in the sheet.
        if formulas.isEmpty, isWritten { formulas = lines }
        guard !formulas.isEmpty else {
            error = "Select a formula such as y = 2x + 1"
            return
        }
        controller.askForGraph(of: formulas)
    }
}
