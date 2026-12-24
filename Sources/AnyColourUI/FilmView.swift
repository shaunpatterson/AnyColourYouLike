import AVFoundation
import QuartzCore

#if canImport(AppKit)
    import AppKit
    typealias PlatformView = NSView
#else
    import UIKit
    typealias PlatformView = UIView
#endif

/// A view that touches and clicks go through.
class PassiveView: PlatformView {
    override init(frame: CGRect) {
        super.init(frame: frame)
        #if canImport(AppKit)
            autoresizingMask = [.width, .height]
        #else
            autoresizingMask = [.flexibleWidth, .flexibleHeight]
            isUserInteractionEnabled = false
        #endif
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { nil }

    #if canImport(AppKit)
        override var isFlipped: Bool { true }

        override func hitTest(_: NSPoint) -> NSView? { nil }
    #endif
}

/// Shows a video anywhere in the view, at any angle.
final class FilmView: PassiveView {
    let film = AVPlayerLayer()

    /// What is shown. A video can only be seen in one place at a time.
    var player: AVPlayer? {
        get { film.player }
        set { if film.player !== newValue { film.player = newValue } }
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        // Like the poster, which fills the card whatever its shape.
        film.videoGravity = .resize
        #if canImport(AppKit)
            wantsLayer = true
            layer?.addSublayer(film)
        #else
            layer.addSublayer(film)
        #endif
    }

    /// Shows the video in `frame`, turned clockwise about its middle.
    func place(_ frame: CGRect, angle: Double) {
        CATransaction.begin()
        // Otherwise it would trail behind the board.
        CATransaction.setDisableActions(true)
        film.bounds = CGRect(origin: .zero, size: frame.size)
        film.position = CGPoint(x: frame.midX, y: frame.midY)
        film.setAffineTransform(CGAffineTransform(rotationAngle: angle))
        CATransaction.commit()
    }
}
