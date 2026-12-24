import AnyColourCore
import CoreGraphics

extension BoardRenderer {
    /// Draws the visible part of a picture over its frame. False when there is nothing to show for it.
    func drawContents(of picture: Picture, in context: CGContext) -> Bool {
        let frame = picture.frame.cgRect
        guard let file = images.pdf(picture.asset) else {
            guard let image = images[picture.asset] else { return false }
            let crop = CGRect(
                x: picture.crop.x * Double(image.width), y: picture.crop.y * Double(image.height),
                width: picture.crop.width * Double(image.width), height: picture.crop.height * Double(image.height))
            drawUpright(image.cropping(to: crop) ?? image, in: frame, context: context)
            return true
        }
        let crop = picture.pageCrop
        let (width, height) = (frame.width / crop.width, frame.height / crop.height)
        context.clip(to: frame)
        return file.draw(
            page: picture.page ?? 1,
            in: CGRect(x: frame.minX - crop.x * width, y: frame.minY - crop.y * height, width: width, height: height),
            scale: outlines ? nil : scale, context: context)
    }
}

extension Picture {
    /// The crop, or everything if a stranger's file asks for next to nothing or for more than there is.
    var pageCrop: Rect {
        let whole = Rect(x: 0, y: 0, width: 1, height: 1)
        let valid = 0.0...1.0
        return valid.contains(crop.x) && valid.contains(crop.y) && (0.01...1).contains(crop.width)
            && (0.01...1).contains(crop.height) ? crop : whole
    }
}
