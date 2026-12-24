import AnyColourCanvas
import AnyColourCore
import Foundation

/// Taking words from the PDF pages on the board, and going back to where they were taken from.
extension AppModel {
    var showsPDFs: Bool { images.hasPDFs }

    /// Whether there may be a page to pick words on: one is selected, or while reading there are PDFs on the board.
    /// Which of them is meant is only worked out when it is asked for, as it changes with every step of a scroll.
    var canPickWords: Bool {
        guard let controller else { return false }
        return controller.isPickingWords || (controller.isReading ? showsPDFs : selectedPage != nil)
    }

    /// The only PDF page among what is selected.
    private var selectedPage: Item? {
        guard let controller, let editor, !editor.selection.isEmpty else { return nil }
        let pages = editor.selectedItems.filter { item in
            if case .picture(let picture) = item.content { picture.page != nil } else { false }
        }
        return pages.count == 1 && controller.canPickWords(on: pages[0]) ? pages[0] : nil
    }

    /// The PDF page that takes up most of the view.
    private var pageInView: Item? {
        guard let controller, let area = visibleRect else { return nil }
        return controller.editor.board.visibleItems.filter { $0.bounds.overlap(with: area) > 0 }
            .filter(controller.canPickWords)
            .max { $0.bounds.overlap(with: area) < $1.bounds.overlap(with: area) }
    }

    /// Starts picking words on the page in hand, or stops.
    func togglePickingWords() {
        guard let controller else { return }
        if controller.isPickingWords {
            controller.endPickingWords()
        } else if let page = controller.isReading ? pageInView : selectedPage {
            pickWords(on: page)
        } else {
            error = "There is no PDF page in view."
        }
    }

    @discardableResult
    func pickWords(on page: Item) -> Bool {
        guard let controller, case .picture(let picture) = page.content, let file = images.pdf(picture.asset)
        else { return false }
        if controller.beginPickingWords(on: page.id, file.words(ofPage: picture.page ?? 1)) { return true }
        error = "That page has no text to select. If it is a scan, Add Its Text to Board can read it."
        return false
    }

    func copyPassage(to pasteboard: any SystemPasteboard) {
        guard let passage = controller?.passage else { return }
        pasteboard.write(text: passage.text)
        controller?.noteCopied()
    }

    /// The page that the one note selected is from, if it can be gone to.
    var sourceInHand: Item? {
        guard let editor, editor.selection.count == 1, let note = editor.selectedItems.first else { return nil }
        return editor.sourcePage(of: note)
    }

    @discardableResult
    func goToSource(of id: UUID) -> Bool {
        if controller?.goToSource(of: id, viewWidth: viewSize.width, viewHeight: viewSize.height) == true {
            return true
        }
        error = "The page this is from is no longer on the board."
        return false
    }

    /// Carries out a VoiceOver action, some of which need more than the canvas.
    func carryOut(_ action: CanvasElement.Action, on id: UUID) -> Bool {
        switch action {
        case .selectText: return editor?.item(id).map(pickWords) ?? false
        case .source: return goToSource(of: id)
        default:
            guard controller?.perform(action, on: id) == true else { return false }
            if case .follow(let target, _) = action { bringIntoView(target) }
            return true
        }
    }
}
