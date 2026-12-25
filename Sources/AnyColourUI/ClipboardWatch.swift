import AnyColourCore
import SwiftUI

/// Keeps `clipboardHoldsWords` right. The system does not say when another app copies something, so this looks when
/// the app is turned to again, and on a Mac whenever a menu opens.
struct ClipboardWatch: ViewModifier {
    let model: AppModel
    @Environment(\.appearsActive) private var isActive

    func body(content: Content) -> some View {
        content
            .onChange(of: isActive, initial: true) { model.lookAtClipboard(GeneralPasteboard()) }
            .onReceive(NotificationCenter.default.publisher(for: Self.sign)) { _ in
                model.lookAtClipboard(GeneralPasteboard())
            }
    }

    #if os(macOS)
        private static let sign = NSMenu.didBeginTrackingNotification
    #else
        /// Something was copied in this app.
        private static let sign = UIPasteboard.changedNotification
    #endif
}
