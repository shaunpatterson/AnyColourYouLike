import Foundation

/// The title above a frame. On screen it keeps its size whatever the zoom, so its measurements are in view points;
/// `unit` is how many board units make one of those.
public enum FrameTitle {
    public static let fontSize = 15.0
    /// Between the title and the frame.
    static let gap = 4.0
    static let height = 20.0
    /// Where a title is, for things laid out around a frame, in board units at full size.
    static let room = height + gap
    /// A finger needs this much, the band along the frame's edge included.
    private static let touchHeight = 44.0
    private static let leastWidth = 44.0
    /// A narrow frame may still show this much of its title.
    private static let leastRoom = 64.0
    /// Wider than most letters, so that all of the title can be picked.
    private static let letterWidth = 9.5
    private static let lengthLimit = 200
    private static let fieldHeight = 34.0

    /// On one line, and never empty: an untitled frame still needs something to take hold of.
    public static func text(of item: Item) -> String {
        let line = tidied(item.text.prefix(lengthLimit)).trimmingCharacters(in: .whitespaces)
        return line.isEmpty ? "Frame" : line
    }

    static func tidied(_ text: some StringProtocol) -> String {
        String(text.map { $0.isNewline ? " " : $0 })
    }

    /// The widest a title may be before it is cut short.
    public static func widthLimit(of item: Item, unit: Double) -> Double { max(item.frame.width, leastRoom * unit) }

    /// Where the title is drawn, and may be picked.
    public static func box(of item: Item, unit: Double) -> Rect {
        let wanted = max(leastWidth, Double(text(of: item).count) * letterWidth) * unit
        return Rect(
            x: item.frame.x, y: item.frame.y - (gap + height) * unit,
            width: min(wanted, widthLimit(of: item, unit: unit)), height: height * unit)
    }

    /// The same with room around it for a finger.
    static func touchBox(of item: Item, unit: Double) -> Rect {
        var box = box(of: item, unit: unit)
        box.y = item.frame.y - touchHeight * unit
        box.height = touchHeight * unit
        return box
    }

    /// Where the field for changing the title goes.
    public static func field(for item: Item, unit: Double) -> Rect {
        Rect(x: item.frame.x, y: item.frame.y - fieldHeight * unit, width: item.frame.width, height: fieldHeight * unit)
    }
}
