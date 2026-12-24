import AnyColourCore
import SwiftUI

#if canImport(UIKit)
    import UIKit
#else
    import AppKit
#endif

/// The board for people to watch on a second screen: what the presenter sees, without tools, selection or menus.
public struct AudienceView: View {
    private let model: AppModel

    public init(model: AppModel) { self.model = model }

    public var body: some View {
        AudienceCanvas(model: model)
            .ignoresSafeArea()
            .accessibilityElement()
            .accessibilityLabel("Audience View")
            .accessibilityIdentifier("audience")
    }
}

#if canImport(UIKit)
    private struct AudienceCanvas: UIViewRepresentable {
        let model: AppModel

        func makeUIView(context _: Context) -> AudienceDrawing { AudienceDrawing(model: model) }
        func updateUIView(_: AudienceDrawing, context _: Context) {
            // It watches the model itself.
        }
    }
#else
    private struct AudienceCanvas: NSViewRepresentable {
        let model: AppModel

        func makeNSView(context _: Context) -> AudienceDrawing { AudienceDrawing(model: model) }
        func updateNSView(_: AudienceDrawing, context _: Context) {
            // It watches the model itself.
        }
    }
#endif

/// Draws again whenever anything it has shown changes. A held picture depends on nothing, so it is drawn once.
final class AudienceDrawing: PlatformView {
    private let model: AppModel
    /// Keeps what it has drawn of one board.
    private var brush: (controller: CanvasController, painter: CanvasPainter)?

    init(model: AppModel) {
        self.model = model
        super.init(frame: .zero)
        #if canImport(UIKit)
            contentMode = .redraw
        #endif
        model.audience.drawing = self
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { nil }

    private func paint(_ context: CGContext) {
        withObservationTracking {
            draw(in: context)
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

    private func draw(in context: CGContext) {
        context.setFillColor(CGColor(gray: 0, alpha: 1))
        context.fill(CGRect(origin: .zero, size: bounds.size))
        if case .held(let held) = model.audience.sight {
            // Nothing will be drawn for a while, and what the painter keeps is large.
            brush = nil
            if let image = held.image { show(image, in: context) }
            return
        }
        guard let controller = model.controller, let area = model.audienceArea else {
            brush = nil
            return
        }
        let painter = brush.flatMap { $0.controller === controller ? $0.painter : nil } ?? CanvasPainter()
        brush = (controller, painter)
        let audience = CanvasPainter.Audience(
            area: area, size: bounds.size, pixelScale: pixelScale,
            dark: controller.editor.board.isDark(inDarkMode: inDarkMode))
        painter.paint(controller, images: model.images, for: audience, in: context)
    }

    /// As large as fits, should the screen have changed since.
    private func show(_ image: CGImage, in context: CGContext) {
        let (width, height) = (Double(image.width), Double(image.height))
        let scale = min(bounds.width / width, bounds.height / height)
        let size = CGSize(width: width * scale, height: height * scale)
        context.saveGState()
        // Pictures are drawn upward.
        context.translateBy(x: 0, y: bounds.height)
        context.scaleBy(x: 1, y: -1)
        context.interpolationQuality = .high
        context.draw(
            image,
            in: CGRect(
                x: (bounds.width - size.width) / 2, y: (bounds.height - size.height) / 2, width: size.width,
                height: size.height))
        context.restoreGState()
    }

    /// What the screen shows, for keeping. `nil` before there is a screen to show it on.
    func picture() -> CGImage? {
        let (width, height) = (Int(bounds.width * pixelScale), Int(bounds.height * pixelScale))
        guard width > 0, height > 0, let space = CGColorSpace(name: CGColorSpace.displayP3),
            let context = CGContext(
                data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0, space: space,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { return nil }
        context.translateBy(x: 0, y: Double(height))
        context.scaleBy(x: pixelScale, y: -pixelScale)
        draw(in: context)
        return context.makeImage()
    }

    #if canImport(UIKit)
        private var pixelScale: Double { traitCollection.displayScale }
        private var inDarkMode: Bool { traitCollection.userInterfaceStyle == .dark }

        override func draw(_: CGRect) {
            if let context = UIGraphicsGetCurrentContext() { paint(context) }
        }
    #else
        private var pixelScale: Double { Double(window?.backingScaleFactor ?? 2) }
        private var inDarkMode: Bool { effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua }

        override var isFlipped: Bool { true }

        override func draw(_: NSRect) {
            if let context = NSGraphicsContext.current?.cgContext { paint(context) }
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
            model.audience.joined()
            follow(model)
        }

        public func sceneDidDisconnect(_: UIScene) {
            guard window != nil else { return }
            window = nil
            Self.model?.audience.left()
        }

        /// The board alone while there is something to show, if that is what the person wants.
        private func follow(_ model: AppModel) {
            withObservationTracking {
                window?.isHidden = !model.showsAudience
            } onChange: { [weak self] in
                Task { @MainActor in self?.follow(model) }
            }
        }
    }
#endif

/// Shows the board alone on a second screen, and chooses what of it.
struct AudienceItem: MenuContent {
    /// Holds, and lets go again.
    private static let holdKey = KeyboardShortcut("p", modifiers: [.command, .option])

    let model: AppModel

    var entries: [MenuEntry] {
        let audience = model.audience
        MenuCommand("Audience View") { audience.toggle(for: model) }
            .ticked(audience.isOn)
            .accessibilityIdentifier("audienceView")
        SubMenu("Second Screen") {
            for mode in AudienceMode.allCases {
                let takesKey = mode == (audience.mode == .held ? .following : .held)
                MenuCommand(mode.title) { model.showAudience(mode) }
                    .ticked(audience.mode == mode)
                    .keyboardShortcut(takesKey ? Self.holdKey : nil)
            }
        }
        .disabled(!model.canDirectAudience)
    }
}
