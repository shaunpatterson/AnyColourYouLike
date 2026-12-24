import Foundation

/// Labels beside a line rather than on it.
package extension Connector {
    static let besideStyle = TextStyle(size: 14, alignment: .center)
    /// Clear space between the words and the line, and between them and its ends.
    static let besideGap = 4.0
    static let besideInset = 8.0
    /// Even beside a short line there is room for a word.
    private static let leastRoom = 64.0
    /// How wide words to the right of an upright line may become.
    static let uprightRoom = 190.0

    /// The part of the line in the middle, which the words are beside.
    private var middlePart: (from: Point, to: Point) {
        let line = polyline
        return (line[(line.count - 1) / 2], line[line.count / 2])
    }

    /// Whether the words go to the right rather than above.
    var isLabelledRight: Bool {
        let (a, b) = middlePart
        return abs(b.x - a.x) < abs(b.y - a.y)
    }

    /// Lines of words are broken to fit in this.
    var besideWidth: Double {
        let (a, b) = middlePart
        return isLabelledRight ? Self.uprightRoom : max(Self.leastRoom, abs(b.x - a.x) - 2 * Self.besideInset)
    }

    /// Where words of a certain size go.
    func besideBox(width: Double, height: Double) -> Rect {
        let (a, b) = middlePart
        if isLabelledRight {
            let x = max(a.x, b.x) + Self.besideInset
            return Rect(x: x, y: (a.y + b.y - height) / 2, width: width, height: height)
        }
        return Rect(
            x: (a.x + b.x - width) / 2, y: min(a.y, b.y) - Self.besideGap - lineWidth / 2 - height, width: width,
            height: height)
    }

    /// All that the words could cover, however they turn out to be set.
    internal var besideExtent: Rect {
        let words = TextRoom((label ?? "") + (showsLength == true ? ", 0,000,000,000.00 mm" : ""), Self.besideStyle)
        // `spill` leaves the margin that boxes have.
        let place = Rect(x: 0, y: 0, width: besideWidth + 16, height: 0)
        let size = words.spill(from: place, centred: false)
        return besideBox(width: size.width, height: size.height).insetBy(-Self.besideInset)
    }
}
