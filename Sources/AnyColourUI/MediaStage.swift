import AnyColourCanvas
import AnyColourCore
import CoreGraphics
import Observation

#if canImport(AppKit)
    import AppKit
#else
    import UIKit
#endif

/// Shows the playing video on its card, inside the canvas view: over the board, under the Pencil's ink.
/// It never takes a touch, so everything on the board can be picked as if nothing were playing.
final class MediaStage: PassiveView {
    private let model: AppModel
    let screen = FilmView()
    let front: MediaFront

    init(model: AppModel) {
        self.model = model
        front = MediaFront(model: model) { model.playback?.item }
        super.init(frame: .zero)
        #if canImport(AppKit)
            wantsLayer = true
        #endif
        addSubview(screen)
        addSubview(front)
        follow()
    }

    /// Keeps up with the card and the viewport from now on.
    private func follow() {
        withObservationTracking {
            arrange()
        } onChange: { [weak self] in
            Task { @MainActor in self?.follow() }
        }
    }

    private func arrange() {
        guard let playback = model.playback, let player = playback.film, !playback.expanded,
            let controller = model.controller, let item = controller.editor.item(playback.item)
        else {
            isHidden = true
            // The full player shows the same video.
            screen.player = nil
            return
        }
        screen.place(MediaPlacement(of: item, viewport: controller.viewport).card.cgRect, angle: item.rotation)
        screen.player = player
        if isHidden {
            isHidden = false
            front.redraw()
        }
    }
}

/// Draws again, over a video or web page, whatever is in front of its card.
final class MediaFront: PassiveView {
    private let model: AppModel
    private let card: () -> UUID?

    init(model: AppModel, card: @escaping () -> UUID?) {
        (self.model, self.card) = (model, card)
        super.init(frame: .zero)
        #if canImport(UIKit)
            isOpaque = false
            contentMode = .redraw
        #endif
    }

    func redraw() {
        #if canImport(AppKit)
            needsDisplay = true
        #else
            setNeedsDisplay()
        #endif
    }

    #if canImport(AppKit)
        override func draw(_: NSRect) {
            paint(
                in: NSGraphicsContext.current?.cgContext, pixelScale: Double(window?.backingScaleFactor ?? 2),
                dark: effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua)
        }
    #else
        override func draw(_: CGRect) {
            paint(
                in: UIGraphicsGetCurrentContext(), pixelScale: traitCollection.displayScale,
                dark: traitCollection.userInterfaceStyle == .dark)
        }
    #endif

    private func paint(in context: CGContext?, pixelScale: Double, dark: Bool) {
        guard let context else { return }
        withObservationTracking {
            guard let controller = model.controller, let playing = card() else { return }
            CanvasPainter.paint(
                controller, inFrontOf: playing, images: model.images, pixelScale: pixelScale,
                dark: controller.editor.board.isDark(inDarkMode: dark), in: context)
        } onChange: { [weak self] in
            Task { @MainActor in self?.redraw() }
        }
    }
}
