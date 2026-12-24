import Observation
import SwiftUI

#if canImport(AppKit)
    import AppKit
#endif

/// Whether a second screen shows the board alone. An iPad's second screen mirrors the iPad otherwise; on a Mac this is
/// a window to put on a projector or share in a call.
@MainActor
@Observable
final class AudienceScreen: NSObject {
    #if canImport(AppKit)
        /// A window that nobody asked for would be in the way.
        private(set) var isOn = false
        @ObservationIgnored private(set) var window: NSWindow?
    #else
        /// A screen that somebody has joined is there to be used.
        private(set) var isOn = true
    #endif

    func toggle(for model: AppModel) {
        isOn.toggle()
        #if canImport(AppKit)
            if isOn { open(model) } else { window?.close() }
        #endif
    }
}

#if canImport(AppKit)
    extension AudienceScreen: NSWindowDelegate {
        private static let size = NSSize(width: 960, height: 540)

        /// On a Mac with a second screen it starts there, full screen.
        private func open(_ model: AppModel) {
            let screens = NSScreen.screens
            let other = screens.count > 1 ? screens.first { $0 != NSApplication.shared.keyWindow?.screen } : nil
            let made = NSWindow(
                contentRect: NSRect(origin: other?.frame.origin ?? .zero, size: Self.size),
                styleMask: [.titled, .closable, .resizable, .miniaturizable], backing: .buffered, defer: false)
            made.title = "Audience View"
            made.isReleasedWhenClosed = false
            made.collectionBehavior = [.fullScreenPrimary]
            made.contentView = NSHostingView(rootView: AudienceView(model: model))
            made.delegate = self
            if other == nil { made.center() }
            made.orderFront(nil)
            if other != nil { made.toggleFullScreen(nil) }
            window = made
        }

        func windowWillClose(_: Notification) { (window, isOn) = (nil, false) }
    }
#endif
