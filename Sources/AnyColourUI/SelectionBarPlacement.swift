import AnyColourCore
import CoreGraphics

/// Where the selection bar goes: above the selection, else below it, else inside it; always whole and on screen.
struct SelectionBarPlacement {
    /// Clear space between the bar and the canvas's edges, and between the bar and the selection's handles.
    static let margin = 8.0
    /// How far a handle reaches from its middle, to the eye and to a fingertip.
    static let handleReach = 14.0

    let bar: CGSize
    let canvas: CGSize
    /// The hand to keep clear of. With none, the bar is centred over the selection.
    var hand: WritingHand?

    /// The middle of the bar, or `nil` when the selection is out of sight.
    /// `rotationHandle` is the middle of the handle above the selection, if there is one.
    func centre(for selection: CGRect, rotationHandle: CGPoint?) -> CGPoint? {
        // Not `intersects`, which is false for the empty box around a level line.
        guard selection.maxX >= 0, selection.minX <= canvas.width, selection.maxY >= 0,
            selection.minY <= canvas.height
        else { return nil }
        let clear = Self.handleReach + Self.margin
        let above = min(selection.minY, rotationHandle?.y ?? selection.minY) - clear - bar.height
        let below = selection.maxY + clear
        let last = canvas.height - Self.margin - bar.height
        // With no room outside the box, the foot of the canvas is furthest from the handle.
        let top = above >= Self.margin ? above : min(below, last)
        return CGPoint(x: centre(near: middle(over: selection)), y: max(0, top) + bar.height / 2)
    }

    /// Level with the end of the selection the hand is on when the bar is longer than the selection, so that it
    /// reaches away from the hand, and with the other end when it is shorter.
    private func middle(over selection: CGRect) -> Double {
        let (left, right) = (selection.minX + bar.width / 2, selection.maxX - bar.width / 2)
        return switch hand {
        case .right: min(left, right)
        case .left: max(left, right)
        case nil: selection.midX
        }
    }

    /// A bar wider than the canvas keeps its first buttons in sight.
    private func centre(near x: Double) -> Double {
        let half = bar.width / 2 + Self.margin
        return max(half, min(canvas.width - half, x))
    }
}
