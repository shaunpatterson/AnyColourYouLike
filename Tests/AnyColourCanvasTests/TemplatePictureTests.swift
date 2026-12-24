import AnyColourCanvas
import AnyColourCore
import CoreGraphics
import Foundation
import Testing

/// The red, green and blue of every pixel, from 0 to 255.
private func pixels(_ image: CGImage) throws -> [[Int]] {
    let bytes = try #require(image.dataProvider?.data as Data?)
    return (0..<image.height).flatMap { y in
        (0..<image.width).map { x in
            let start = y * image.bytesPerRow + x * image.bitsPerPixel / 8
            return (0..<3).map { Int(bytes[start + $0]) }
        }
    }
}

struct TemplatePictureTests {
    @Test(arguments: Templates.all.map(Optional.some) + [nil])
    func everyPictureShowsTheTemplateInLightAndDark(template: BoardTemplate?) async throws {
        let blank = Board(title: "")
        let board = template?.fill(blank).board ?? blank
        for dark in [false, true] {
            let image = try #require(await BoardRenderer.picture(of: board, width: 240, inDarkMode: dark))
            #expect(image.width == 240 && image.height == 180)
            let all = try pixels(image)
            let corner = try #require(all.first)
            #expect(corner.allSatisfy { dark ? $0 < 80 : $0 > 200 }, "the canvas is as light or dark as the screen")
            // Dots, or else what is on the board as well.
            let drawn = all.count { abs($0[0] - corner[0]) > 20 }
            #expect(drawn > (template == nil ? 20 : 500))
        }
    }

    /// Text over a filled box keeps its color in Dark Mode, as the box does, so it must not be one that turns white.
    @Test(arguments: Templates.all)
    func textCanBeReadInDarkModeToo(template: BoardTemplate) {
        let items = template.items(at: .zero)
        for (i, item) in items.enumerated() {
            guard case .text(let text) = item.content else { continue }
            let isOnFill = items[..<i].contains { under in
                guard case .shape(let shape) = under.content, let fill = shape.fill, fill.a == 1 else { return false }
                return under.frame.contains(item.frame.center)
            }
            let turns = BoardRenderer.adapted(text.style.color) != text.style.color
            #expect(turns != isOnFill, "\(text.text)")
        }
    }
}
