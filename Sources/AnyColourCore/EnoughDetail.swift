import Foundation

/// How many pixels a picture needs for the size it has on the board.
public enum EnoughDetail {
    /// Pixels to a point: twice as sharp as it has to be when the board is shown at 100%.
    private static let perPoint = 2.0
    /// No picture gets a longest side shorter than this, whatever its size on the board.
    private static let leastSide = 2_048.0

    /// How long the longest side of a picture of `width` by `height` pixels has to be for all the places it is shown
    /// in, or `nil` if it has no pixels to spare. What a crop hides counts too, as the crop can be changed.
    public static func longestSide(width: Int, height: Int, shownAs pictures: [Picture]) -> Int? {
        let (across, down) = (Double(width), Double(height))
        let longest = max(across, down)
        guard min(across, down) > 0, !pictures.isEmpty else { return nil }
        let scale = pictures.reduce(leastSide / longest) { scale, picture in
            max(
                scale, perPoint * abs(picture.frame.width / picture.crop.width) / across,
                perPoint * abs(picture.frame.height / picture.crop.height) / down)
        }
        guard scale < 1 else { return nil }
        return Int((longest * scale).rounded(.up))
    }

    /// Whether a smaller copy is worth having. Coding a picture or video again always costs a little of it.
    public static func isWorthwhile(_ bytes: Int, insteadOf old: Int) -> Bool { bytes <= old / 10 * 9 }
}
