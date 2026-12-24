import AnyColourCore
import CoreGraphics

public extension BoardRenderer {
    /// A small picture of a board as it looks on screen, with its paper, `width` pixels wide and three quarters as
    /// high. Drawn away from the main thread but for any ink.
    @concurrent
    static func picture(of board: Board, width: Int, inDarkMode dark: Bool) async -> CGImage? {
        let size = CGSize(width: width, height: width * 3 / 4)
        let content = Exporter.contentRect(board) ?? Rect(x: 0, y: 0, width: 400, height: 300)
        let scale = min(size.width / content.width, size.height / content.height)
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
            let context = CGContext(
                data: nil, width: width, height: Int(size.height), bitsPerComponent: 8, bytesPerRow: 0, space: space,
                bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)
        else { return nil }
        let area = PixelRect(minX: 0, minY: 0, maxX: width, maxY: Int(size.height))
        let grid = PixelGrid(
            scale: scale,
            offset: Point(
                x: content.center.x * scale - size.width / 2, y: content.center.y * scale - size.height / 2))
        context.translateBy(x: 0, y: size.height)
        context.scaleBy(x: 1, y: -1)
        context.concatenate(grid.transform(from: area))
        var renderer = BoardRenderer(scale: scale, dark: board.isDark(inDarkMode: dark))
        renderer.shadowUnit = CGSize(width: scale, height: -scale)
        let drawing = PatientDrawing(
            renderer: renderer, scene: Scene(board: board, index: BoardIndex(board.items)), grid: grid)
        guard (try? await drawing.draw(area, in: context) { _ in }) != nil else { return nil }
        return context.makeImage()
    }
}
