import AnyColourCore
import SwiftUI

#if canImport(UIKit)
    import UIKit
#else
    import AppKit
#endif

extension AppModel {
    /// The part of the board an audience sees: the scene being presented, or else what is on the presenter's screen.
    var audienceArea: Rect? {
        guard let controller else { return nil }
        if let presenting, controller.editor.board.scenes.indices.contains(presenting) {
            return controller.editor.board.scenes[presenting].rect
        }
        let viewport = controller.viewport
        guard viewSize.width > 0, viewSize.height > 0 else { return nil }
        return Rect(viewport.origin, viewport.toBoard(Point(x: viewSize.width, y: viewSize.height)))
    }
}

/// The board for people to watch on a second screen: what the presenter sees, without tools, selection or menus.
public struct AudienceView: View {
    private let model: AppModel

    public init(model: AppModel) { self.model = model }

    public var body: some View {
        ZStack {
            Color.black
            if let controller = model.controller {
                AudienceCanvas(model: model, controller: controller).id(model.openID)
            }
        }
        .ignoresSafeArea()
        .accessibilityElement()
        .accessibilityLabel("Audience View")
        .accessibilityIdentifier("audience")
    }
}

#if canImport(UIKit)
    private struct AudienceCanvas: UIViewRepresentable {
        let model: AppModel
        let controller: CanvasController

        func makeUIView(context _: Context) -> AudienceDrawing { AudienceDrawing(model: model, controller: controller) }
        func updateUIView(_ view: AudienceDrawing, context _: Context) { view.setNeedsDisplay() }
    }
#else
    private struct AudienceCanvas: NSViewRepresentable {
        let model: AppModel
        let controller: CanvasController

        func makeNSView(context _: Context) -> AudienceDrawing { AudienceDrawing(model: model, controller: controller) }
        func updateNSView(_ view: AudienceDrawing, context _: Context) { view.needsDisplay = true }
    }
#endif

/// Draws again whenever anything it has shown changes.
private final class AudienceDrawing: PlatformView {
    private let model: AppModel
    private let controller: CanvasController
    private let painter = CanvasPainter()

    init(model: AppModel, controller: CanvasController) {
        (self.model, self.controller) = (model, controller)
        super.init(frame: .zero)
        #if canImport(UIKit)
            contentMode = .redraw
        #endif
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { nil }

    private func paint(_ context: CGContext, pixelScale: Double, inDarkMode: Bool) {
        withObservationTracking {
            guard let area = model.audienceArea else { return }
            let audience = CanvasPainter.Audience(
                area: area, size: bounds.size, pixelScale: pixelScale,
                dark: controller.editor.board.isDark(inDarkMode: inDarkMode))
            painter.paint(controller, images: model.images, for: audience, in: context)
        } onChange: { [weak self] in
            Task { @MainActor in
                #if canImport(UIKit)
                    self?.setNeedsDisplay()
                #else
                    self?.needsDisplay = true
                #endif
            }
        }
    }

    #if canImport(UIKit)
        override func draw(_: CGRect) {
            guard let context = UIGraphicsGetCurrentContext() else { return }
            paint(
                context, pixelScale: traitCollection.displayScale,
                inDarkMode: traitCollection.userInterfaceStyle == .dark)
        }
    #else
        override var isFlipped: Bool { true }

        override func draw(_: NSRect) {
            guard let context = NSGraphicsContext.current?.cgContext else { return }
            paint(
                context, pixelScale: Double(window?.backingScaleFactor ?? 2),
                inDarkMode: effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua)
        }
    #endif
}

#if canImport(UIKit)
    /// Fills a screen joined by cable or AirPlay with the board alone. The iPad's own screen keeps its tools.
    ///
    /// Hiding the window gives the screen back to the system, which then mirrors the iPad.
    public final class AudienceSceneDelegate: UIResponder, UIWindowSceneDelegate {
        /// Set as the app starts, before any screen can join.
        public static var model: AppModel?

        public var window: UIWindow?

        public func scene(_ scene: UIScene, willConnectTo _: UISceneSession, options _: UIScene.ConnectionOptions) {
            guard let screen = scene as? UIWindowScene, let model = Self.model else { return }
            window = UIWindow(windowScene: screen)
            window?.rootViewController = UIHostingController(rootView: AudienceView(model: model))
            follow(model)
        }

        /// The board alone while one is open, if that is what the person wants.
        private func follow(_ model: AppModel) {
            withObservationTracking {
                window?.isHidden = !(model.audience.isOn && model.controller != nil)
            } onChange: { [weak self] in
                Task { @MainActor in self?.follow(model) }
            }
        }
    }
#endif

/// Shows the board alone on a second screen.
struct AudienceItem: MenuContent {
    let model: AppModel

    var entries: [MenuEntry] {
        MenuCommand("Audience View") { model.audience.toggle(for: model) }
            .ticked(model.audience.isOn)
            .accessibilityIdentifier("audienceView")
    }
}
