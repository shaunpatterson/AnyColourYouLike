import Foundation

/// What a web page on a board may open. The page is a stranger's, and so may be the board.
public enum WebPolicy {
    public enum Place: Equatable, Sendable {
        /// Instead of the page being shown.
        case page
        /// A frame inside it.
        case frame
        case newWindow(afterTap: Bool)
    }

    public enum Verdict: Equatable, Sendable { case show, browser, refuse }

    public static func verdict(on url: URL?, in place: Place) -> Verdict {
        switch place {
        case .page: isWeb(url) ? .show : .refuse
        // Empty frames that a page fills in by itself have an address like about:blank.
        case .frame: isWeb(url) || url?.scheme?.lowercased() == "about" ? .show : .refuse
        case .newWindow(let afterTap): isWeb(url) && afterTap ? .browser : .refuse
        }
    }

    public static func isWeb(_ url: URL?) -> Bool {
        ["http", "https"].contains(url?.scheme?.lowercased()) && url?.host()?.isEmpty == false
    }
}

/// Lets each tap open one window, and only shortly after it.
public struct TapPass: Sendable {
    private static let lifetime = 2.0
    private var tapped: TimeInterval?

    public init() {}

    public mutating func tap(at time: TimeInterval) { tapped = time }

    /// Whether a window may open now; uses up the tap.
    public mutating func use(at time: TimeInterval) -> Bool {
        defer { tapped = nil }
        return tapped.map { (0...Self.lifetime).contains(time - $0) } ?? false
    }
}
