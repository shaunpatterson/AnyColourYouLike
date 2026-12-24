import AnyColourCanvas
import AnyColourCore
import Foundation

public extension AppModel {
    // MARK: Handwriting and sums

    private var selectedStrokes: [Stroke] {
        (editor?.selectedItems ?? []).flatMap { item -> [Stroke] in
            guard case .ink(let strokes) = item.content else { return [] }
            return strokes
        }
    }

    /// Replaces the selected handwriting with typed text.
    func convertHandwriting() async {
        guard let editor else { return }
        let strokes = selectedStrokes
        let ids = editor.selection
        guard !strokes.isEmpty, let frame = editor.selectionFrame else { return }
        let text: String
        do { text = try await writing.text(strokes) } catch {
            self.error = "Could not read the handwriting."
            return
        }
        guard !text.isEmpty else {
            error = "No words were recognised."
            return
        }
        let lines = Double(text.split(separator: "\n").count)
        var box = frame
        box.width = max(box.width + 24, 160)
        box.height = max(box.height, lines * 30 + 16)
        let size = min(48, max(17, box.height / lines * 0.6))
        let item = Item(content: .text(TextBox(frame: box, text: text, style: TextStyle(size: size))))
        editor.change { board in
            let replaced = Set(
                board.items.filter { old in
                    guard case .ink = old.content else { return false }
                    return ids.contains(old.id) && board.isEditable(old)
                }.map(\.id))
            board.items.removeAll { replaced.contains($0.id) }
            board.items.append(item)
        }
        editor.selection = [item.id]
    }

    /// Writes the answer after a selected sum, whether it was typed or handwritten.
    func solveSelection() async {
        guard let editor, let frame = editor.selectionFrame else { return }
        let strokes = selectedStrokes
        var sum = editor.selectedItems.first?.text ?? ""
        if !strokes.isEmpty {
            // Vision tends to read a handwritten times sign as the letter.
            sum = ((try? await writing.text(strokes)) ?? "")
                .replacingOccurrences(of: "x", with: "×", options: .caseInsensitive)
        }
        guard let answer = Arithmetic.answer(for: sum) else {
            error = "Select a sum such as 12 × 4 ="
            return
        }
        let box = Rect(x: frame.x + frame.width + 8, y: frame.y, width: Double(answer.count) * 20 + 32, height: 48)
        editor.insert(.text(TextBox(frame: box, text: answer, style: TextStyle(size: 28, color: .blue))))
    }
}
