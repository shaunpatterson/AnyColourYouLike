import SwiftUI

/// Commands that belong to the text being typed, when there is some, before the board.
enum TextFieldCommand {
    case delete, selectAll

    #if canImport(AppKit)
        private var action: Selector {
            switch self {
            case .delete: #selector(NSText.delete(_:))
            case .selectAll: #selector(NSText.selectAll(_:))
            }
        }

        @MainActor
        func run(otherwise board: () -> Void) {
            guard NSApp?.keyWindow?.firstResponder is NSText else {
                board()
                return
            }
            NSApp.sendAction(action, to: nil, from: nil)
        }
    #else
        /// Text fields on iPad take editing commands before the board's buttons see them.
        @MainActor
        func run(otherwise board: () -> Void) { board() }
    #endif
}
