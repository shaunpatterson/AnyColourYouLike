#if canImport(UIKit)
    import UIKit
    import UniformTypeIdentifiers

    /// The iPad pasteboard. Asking what it holds is silent; reading it may ask the user first.
    struct GeneralPasteboard: SystemPasteboard {
        var board = UIPasteboard.general

        var holdsBoardItems: Bool { board.contains(pasteboardTypes: [Incoming.boardItemsType]) }

        func contents() async -> [Incoming] { await Incoming.load(board.itemProviders).value }

        var mayHoldWords: Bool { board.hasStrings || board.contains(pasteboardTypes: Self.wordFiles) }

        private static let wordFiles = [UTType.plainText, .commaSeparatedText, .tabSeparatedText].map(\.identifier)

        func words() async -> String? { await Incoming.loadWords(board.itemProviders).value }

        func claimForBoardItems(text: String) {
            var item: [String: Any] = [Incoming.boardItemsType: Data([1])]
            if !text.isEmpty { item[UTType.utf8PlainText.identifier] = text }
            board.items = [item]
        }

        func write(png: Data) { board.setData(png, forPasteboardType: UTType.png.identifier) }

        func write(text: String) { board.string = text }

        /// Text fields on iPad take editing commands before the board's buttons see them.
        static func sendToTextField(_: EditCommand) -> Bool { false }
    }
#endif
