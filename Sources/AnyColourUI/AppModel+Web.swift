import AnyColourCore
import Foundation

extension AppModel {
    /// Loads the page a link card points at and shows it on the card, enlarging a small one. Only ever called because
    /// the person asked: a board that is opened shows its cards.
    func showWebPage(on id: UUID) {
        guard let editor, case .link(let card) = editor.item(id)?.content else { return }
        guard let url = WebAddress.url(card.url) else {
            error = "That is not a web address."
            return
        }
        guard editor.board.canShowPage(card.url, on: id, presenting: presenting) else { return }
        closeWebPage()
        editor.makeRoomForPage(on: id)
        let visit = WebVisit(item: id, address: card.url, url: url, stage: web)
        web.visit = visit
        watch(visit)
    }

    func closeWebPage() {
        web.visit?.end()
        web.visit = nil
    }

    /// Closes the page once its card is deleted, hidden or pointed elsewhere, or the presentation leaves it.
    private func watch(_ visit: WebVisit) {
        watchBoard { [weak self, weak visit] in
            guard let self, let visit, web.visit === visit else { return false }
            if editor?.board.canShowPage(visit.address, on: visit.item, presenting: presenting) == true { return true }
            closeWebPage()
            return false
        }
    }

    /// The link card selected on its own, if there is one.
    var selectedLink: UUID? {
        guard let items = editor?.selectedItems, items.count == 1, case .link = items[0].content else { return nil }
        return items[0].id
    }
}
