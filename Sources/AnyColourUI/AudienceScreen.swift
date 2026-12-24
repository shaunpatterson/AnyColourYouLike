import AnyColourCore
import CoreGraphics
import Foundation
import Observation
import SwiftUI

#if canImport(AppKit)
    import AppKit
#endif

/// What a second screen can be asked to show.
enum AudienceMode: CaseIterable {
    case following, held, wholePage

    var title: String {
        switch self {
        case .following: "Follow Me"
        case .held: "Hold"
        case .wholePage: "Whole Page"
        }
    }

    var icon: String {
        switch self {
        case .following: "viewfinder"
        case .held: "pause.fill"
        case .wholePage: "doc"
        }
    }
}

/// A picture that stands still on the second screen. It is only a picture, so nothing that happens to the board can
/// show in it.
struct HeldPicture {
    /// The board it is of; `nil` once it has been taken off the screen.
    let board: UUID?
    /// Whether the board was locked already. Its owner has then chosen to show it all the same.
    let wasLocked: Bool
    let image: CGImage?
}

/// A frame shown whole.
struct AudiencePage {
    let frame: UUID
    /// Where it was when it was chosen.
    let place: Rect
}

/// Whether a second screen shows the board alone, and what of it. An iPad's second screen mirrors the iPad otherwise;
/// on a Mac this is a window to put on a projector or share in a call.
@MainActor
@Observable
final class AudienceScreen: NSObject {
    enum Sight {
        case following
        case held(HeldPicture)
        /// `nil` shows all of the board.
        case wholePage(AudiencePage?)
    }

    /// Kept while the screen is unplugged: a loose cable must not show what is being held back.
    private(set) var sight = Sight.following
    /// What is on the second screen, to take a picture of.
    @ObservationIgnored weak var drawing: AudienceDrawing?

    #if canImport(AppKit)
        /// A window that nobody asked for would be in the way.
        private(set) var isOn = false
        @ObservationIgnored private(set) var window: NSWindow?
        var isConnected: Bool { isOn }
    #else
        /// A screen that somebody has joined is there to be used.
        private(set) var isOn = true
        /// How many are joined.
        private var screens = 0
        var isConnected: Bool { isOn && screens > 0 }

        func joined() { screens += 1 }
        func left() { screens -= 1 }
    #endif

    var mode: AudienceMode {
        switch sight {
        case .following: .following
        case .held: .held
        case .wholePage: .wholePage
        }
    }

    /// Whether a held picture had to go because its board was locked or deleted.
    var isBlank: Bool {
        guard case .held(let held) = sight else { return false }
        return held.board == nil
    }

    func toggle(for model: AppModel) {
        isOn.toggle()
        #if canImport(AppKit)
            if isOn { open(model) } else { window?.close() }
        #else
            follow()
        #endif
    }

    func follow() { sight = .following }

    func show(_ page: AudiencePage?) { sight = .wholePage(page) }

    /// Keeps what the screen shows now. Asked again, it keeps what it has.
    func hold(_ board: UUID, isLocked: Bool) {
        if mode == .held { return }
        sight = .held(HeldPicture(board: board, wasLocked: isLocked, image: drawing?.picture()))
    }

    /// Takes a held picture of this board off the screen. What the presenter is doing meanwhile still does not show.
    func blank(_ board: UUID) {
        guard case .held(let held) = sight, held.board == board else { return }
        sight = .held(HeldPicture(board: nil, wasLocked: false, image: nil))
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
            // The animation of closing holds a thread until the display has shown it, which one that has just been
            // unplugged may never do.
            made.animationBehavior = .none
            made.contentView = NSHostingView(rootView: AudienceView(model: model))
            made.delegate = self
            if other == nil { made.center() }
            made.orderFront(nil)
            if other != nil { made.toggleFullScreen(nil) }
            window = made
        }

        func windowWillClose(_: Notification) {
            (window, isOn) = (nil, false)
            follow()
        }
    }
#endif
