import AnyColourCore
import SwiftUI
import WebKit

#if canImport(AppKit)
    import AppKit
    typealias PlatformViewRepresentable = NSViewRepresentable
#else
    import UIKit
    typealias PlatformViewRepresentable = UIViewRepresentable
#endif

/// The page itself, taking only the touches meant for it.
struct WebPageView: PlatformViewRepresentable {
    let visit: WebVisit
    /// Its top left corner on the canvas.
    let origin: Point
    let magnification: Double
    /// Whether a touch at a point of the canvas is for the page.
    let takes: (Point) -> Bool

    #if canImport(AppKit)
        func makeNSView(context _: Context) -> WebPageHolder { WebPageHolder(frame: .zero) }
        func updateNSView(_ holder: WebPageHolder, context _: Context) { update(holder) }
    #else
        func makeUIView(context _: Context) -> WebPageHolder { WebPageHolder(frame: .zero) }
        func updateUIView(_ holder: WebPageHolder, context _: Context) { update(holder) }
    #endif

    private func update(_ holder: WebPageHolder) {
        holder.takes = { [origin, takes] in takes(Point(x: origin.x + $0.x, y: origin.y + $0.y)) }
        holder.show(visit)
        if visit.view.pageZoom != magnification { visit.view.pageZoom = magnification }
    }
}

/// Holds the web view, and lets touches that are for the board go through to it.
final class WebPageHolder: PlatformView {
    var takes: (CGPoint) -> Bool = { _ in false }
    private var visit: WebVisit?

    func show(_ next: WebVisit) {
        if next.view.superview === self { return }
        visit?.view.removeFromSuperview()
        visit = next
        next.view.frame = bounds
        #if canImport(AppKit)
            next.view.autoresizingMask = [.width, .height]
        #else
            next.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        #endif
        addSubview(next.view)
    }

    #if canImport(AppKit)
        override var isFlipped: Bool { true }

        override func hitTest(_ point: NSPoint) -> NSView? {
            guard let found = super.hitTest(point), takes(convert(point, from: superview)) else { return nil }
            if NSApp.currentEvent?.type == .leftMouseDown { visit?.tapped() }
            return found
        }
    #else
        override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
            guard let found = super.hitTest(point, with: event), takes(point) else { return nil }
            if event?.type == .touches { visit?.tapped() }
            return found
        }
    #endif
}

/// What is in front of the card, drawn again over the page.
struct FrontOfPage: PlatformViewRepresentable {
    let model: AppModel

    private func make() -> MediaFront { MediaFront(model: model) { [model] in model.web.visit?.item } }

    #if canImport(AppKit)
        func makeNSView(context _: Context) -> MediaFront { make() }
        func updateNSView(_: MediaFront, context _: Context) {}
    #else
        func makeUIView(context _: Context) -> MediaFront { make() }
        func updateUIView(_: MediaFront, context _: Context) {}
    #endif
}
