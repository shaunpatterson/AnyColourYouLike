import AnyColourCore
import CoreGraphics
import Foundation
import PencilKit
import Vision

/// Turns ink and pictures of writing into typed text, entirely on the device.
public enum Handwriting {
    public enum Failure: Error { case cannotRender }

    /// Pixels the tallest stroke is drawn at, about the letter size Vision reads best.
    private static let letterPixels = 96.0
    private static let scaleRange = 0.5...8.0
    /// Longest side of the rendered image, to bound memory.
    private static let pixelLimit = 4_096.0
    private static let marginPixels = 48.0
    private static let thinnestPixels = 5.0
    /// Coordinates beyond this come from a damaged file, not from writing.
    private static let coordinateLimit = 1e7

    /// Reads handwriting. Lines are separated by newlines, top to bottom; no writing gives an empty string.
    public static func recognize(_ strokes: [Stroke]) async throws -> String {
        let usable = strokes.filter(isDrawable)
        guard !usable.isEmpty else { return "" }
        // Ink renders on the main actor; the recognition itself does not.
        return try await recognize(image: try await page(usable))
    }

    /// Reads the text in a picture. Lines are separated by newlines, top to bottom.
    public static func recognize(image: CGImage) async throws -> String {
        // Vision rejects images only a couple of pixels across, which cannot hold text anyway.
        guard image.width > 2, image.height > 2 else { return "" }
        var request = RecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = true
        request.automaticallyDetectsLanguage = true
        return lines(try await request.perform(on: image))
    }

    /// Joins the pieces Vision found: those level with each other share a line, read left to right.
    private static func lines(_ observations: [RecognizedTextObservation]) -> String {
        let pieces = observations.compactMap { observation -> (box: CGRect, text: String)? in
            guard let text = observation.topCandidates(1).first?.string else { return nil }
            return (observation.boundingBox.cgRect, text)
        }
        // Vision's origin is the bottom left, so the top line has the largest y.
        var rows: [[(box: CGRect, text: String)]] = []
        for piece in pieces.sorted(by: { $0.box.midY > $1.box.midY }) {
            if let first = rows.last?.first, piece.box.midY > first.box.minY {
                rows[rows.count - 1].append(piece)
            } else {
                rows.append([piece])
            }
        }
        return rows.map { row in row.sorted { $0.box.minX < $1.box.minX }.map(\.text).joined(separator: " ") }
            .joined(separator: "\n")
    }

    private static func isDrawable(_ stroke: Stroke) -> Bool {
        let t = stroke.transform
        let placed = [t.a, t.b, t.c, t.d, t.tx, t.ty].allSatisfy { abs($0) < coordinateLimit }
        return placed && !stroke.points.isEmpty && stroke.createdAt.isFinite
            && stroke.points.allSatisfy { p in
                [p.x, p.y, p.width, p.height].allSatisfy { abs($0) < coordinateLimit }
                    && [p.timeOffset, p.opacity, p.force, p.azimuth, p.altitude, p.secondaryScale, p.threshold]
                        .allSatisfy(\.isFinite)
            }
            && (stroke.mask?.elements.flatMap(\.coordinates).allSatisfy { abs($0) < coordinateLimit } ?? true)
    }

    /// The strokes as solid black pen on white, whatever colour and ink they were written with.
    @MainActor
    private static func page(_ strokes: [Stroke]) throws -> CGImage {
        let tallest = InkRenderer.drawing(strokes).strokes.map(\.renderBounds.height).max() ?? 0
        let wanted = min(max(letterPixels / max(tallest, 1), scaleRange.lowerBound), scaleRange.upperBound)
        let drawing = InkRenderer.drawing(strokes.map { blackPen($0, atLeast: thinnestPixels / wanted) })
        let bounds = drawing.bounds
        guard !bounds.isNull, bounds.width.isFinite, bounds.height.isFinite else { throw Failure.cannotRender }
        let scale = min(wanted, (pixelLimit - 2 * marginPixels) / max(bounds.width, bounds.height, 1))
        let width = Int((bounds.width * scale + 2 * marginPixels).rounded(.up))
        let height = Int((bounds.height * scale + 2 * marginPixels).rounded(.up))
        let area = bounds.insetBy(dx: -marginPixels / scale, dy: -marginPixels / scale)
        guard let ink = InkRenderer.image(drawing, in: area, scale: scale),
            let space = CGColorSpace(name: CGColorSpace.sRGB),
            let context = CGContext(
                data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0, space: space,
                bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)
        else { throw Failure.cannotRender }
        context.setFillColor(CGColor(gray: 1, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        context.draw(ink, in: CGRect(x: 0, y: 0, width: width, height: height))
        guard let page = context.makeImage() else { throw Failure.cannotRender }
        return page
    }

    private static func blackPen(_ stroke: Stroke, atLeast width: Double) -> Stroke {
        var copy = stroke
        copy.inkType = PKInk.InkType.pen.rawValue
        copy.color = .black
        for i in copy.points.indices {
            copy.points[i].width = max(copy.points[i].width, width)
            copy.points[i].height = max(copy.points[i].height, width)
            copy.points[i].opacity = 1
        }
        return copy
    }
}
