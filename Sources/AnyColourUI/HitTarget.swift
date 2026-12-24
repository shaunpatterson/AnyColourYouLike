import SwiftUI

/// Apple's default control size: 44 points under a finger, 28 under a pointer.
enum HitTarget {
    #if os(iOS)
        static let side = 44.0
    #else
        static let side = 28.0
    #endif
    static let spacing = 8.0
}

extension View {
    /// Makes the whole of a comfortable square respond, however small the picture in it.
    func hitTarget() -> some View {
        frame(minWidth: HitTarget.side, minHeight: HitTarget.side).contentShape(.rect)
    }

    /// A Mac sheet is as big as its content asks; on iPad the window decides, and may be narrower than this, or
    /// shorter while its keyboard is up. A least height would push the buttons of the sheet out of it.
    func sheetSize(width: Double, height: Double) -> some View {
        #if os(macOS)
            frame(minWidth: width, minHeight: height)
        #else
            self
        #endif
    }
}

/// An icon in a bar floating over or above the canvas.
struct IconButtonStyle: ButtonStyle {
    var selected = false
    @Environment(\.isEnabled) private var isEnabled

    private static let corner = 8.0
    private static let dimmed = 0.35
    private static let pressed = 0.6

    func makeBody(configuration: Configuration) -> some View {
        let edge = RoundedRectangle(cornerRadius: Self.corner)
        configuration.label
            .labelStyle(.iconOnly)
            .foregroundStyle(configuration.role == .destructive ? Color.red : Color.primary)
            .hitTarget()
            // The outline says "selected" without relying on colour.
            .background { if selected { edge.fill(.tint.opacity(0.2)).strokeBorder(.tint, lineWidth: 2) } }
            .opacity(isEnabled ? configuration.isPressed ? Self.pressed : 1 : Self.dimmed)
            .accessibilityShowsLargeContentViewer()
    }
}
