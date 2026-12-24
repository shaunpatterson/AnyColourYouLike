import UIKit
import XCTest

/// Writing on a sticky note, which goes with the note.
@MainActor
final class NoteUITests: XCTestCase, BoardDriver {
    // XCTest declares these throwing, and an override must match.
    // swiftlint:disable:next unneeded_throws_rethrows
    override func setUp() async throws { launch() }

    // swiftlint:disable:next unneeded_throws_rethrows
    override func tearDown() async throws { app.terminate() }

    /// A place on or near the note, in points from its middle.
    private func place(_ x: Double, _ y: Double) -> XCUICoordinate {
        point(0.4, 0.4).withOffset(CGVector(dx: x, dy: y))
    }

    /// How much black there is in a square on the screen, so many points from the middle of where the note was put.
    private func ink(aroundX x: Double, _ y: Double) throws -> Int {
        // Not `screenPoint`, which counts from the corner of a device held upright.
        let canvas = element("canvas").frame
        let middle = CGPoint(x: canvas.minX + 0.4 * canvas.width + x, y: canvas.minY + 0.4 * canvas.height + y)
        let side = 180.0
        let shot = XCUIScreen.main.screenshot().image
        // Drawn again, because the screen may be turned and its picture not.
        let upright = UIGraphicsImageRenderer(size: CGSize(width: side, height: side)).image { _ in
            shot.draw(at: CGPoint(x: side / 2 - middle.x, y: side / 2 - middle.y))
        }
        let picture = try XCTUnwrap(upright.cgImage)
        let (width, height) = (picture.width, picture.height)
        var bytes = [UInt8](repeating: 0, count: width * height * 4)
        let context = try XCTUnwrap(
            CGContext(
                data: &bytes, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.draw(picture, in: CGRect(x: 0, y: 0, width: width, height: height))
        return stride(from: 0, to: bytes.count, by: 4).count { i in (i..<(i + 3)).allSatisfy { bytes[$0] < 70 } }
    }

    func testWritingGoesWhereItsNoteGoes() throws {
        tap("emptyNewBoard")
        tap("tool-Sticky Note")
        place(0, 0).tap()
        tap("textDone")
        XCTAssertEqual(try ink(aroundX: 0, 0), 0)
        tap("tool-Draw")
        place(-60, -40).press(forDuration: 0.05, thenDragTo: place(50, -50))
        place(-60, -10).press(forDuration: 0.05, thenDragTo: place(60, 0))
        expectCanvas("2 items")
        tap("tool-Select")
        // On the board, so that nothing is selected.
        place(0, 180).tap()
        let written = try ink(aroundX: 0, 0)
        XCTAssertGreaterThan(written, 100)
        keep("note-written")

        // Taken hold of below the writing.
        place(0, 60).press(forDuration: 0.1, thenDragTo: place(300, 90))
        place(0, 180).tap()
        keep("note-moved")
        XCTAssertEqual(try ink(aroundX: 0, 0), 0, "nothing stayed behind")
        let moved = try ink(aroundX: 300, 30)
        XCTAssertLessThan(abs(moved - written), written / 10, "\(moved) for \(written)")
        tap("undo")
        XCTAssertLessThan(abs(try ink(aroundX: 0, 0) - written), written / 10, "one step brings both back")

        // Freed, it stays.
        place(0, 60).tap()
        command("detach", "Detach from Note")
        place(0, 180).tap()
        place(0, 60).press(forDuration: 0.1, thenDragTo: place(300, 90))
        place(0, 180).tap()
        keep("note-detached")
        XCTAssertLessThan(abs(try ink(aroundX: 0, 0) - written), written / 10)
        expectCanvas("2 items")
    }
}
