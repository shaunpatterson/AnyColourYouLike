import AnyColourCore

extension Stroke {
    /// The area the ink itself may cover. PencilKit's inks reach up to the whole point size either side of the
    /// line, twice what `bounds` allows for.
    var inkBounds: Rect {
        let reach = points.reduce(0) { max($0, $1.width, $1.height) }
        let t = transform
        let scale = max(abs(t.a) + abs(t.c), abs(t.b) + abs(t.d), 1)
        return bounds.insetBy(-reach * scale)
    }
}
