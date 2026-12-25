import Foundation

/// Two points on a picture whose distance is known, while they are being put in place.
public struct ScaleMarking: Equatable, Sendable {
    public enum Mark: CaseIterable, Sendable { case first, second }

    public let item: UUID
    /// In unit coordinates of the whole source, so that they stay on what they mark whatever happens to the picture.
    var first: Point
    var second: Point
    /// How wide the source is for its height.
    let proportions: Double

    subscript(mark: Mark) -> Point {
        get { mark == .first ? first : second }
        set { if mark == .first { first = newValue } else { second = newValue } }
    }

    /// The scale at which the points are so many meters apart; `nil` if there is none.
    func scale(meters: Double, _ unit: BoardScale.Unit, bar: PictureScale.Corner?) -> PictureScale? {
        // Measured in heights of the source.
        let apart = hypot((second.x - first.x) * proportions, second.y - first.y)
        guard apart > 1e-6 else { return nil }
        let height = meters / apart
        return PictureScale(width: height * proportions, height: height, unit: unit, bar: bar)
    }
}

/// A press on one of the points, and where both were when it began.
struct ScaleDrag {
    let mark: ScaleMarking.Mark
    let start: Point
    let place: Point
}

/// Setting the scale of a picture.
public extension CanvasController {
    /// Puts two points on the selected picture. `proportions` is how wide the source is for its height, as the
    /// picture may be stretched; without them it is taken as it is. The points start in `view`, where they are seen.
    func beginScaling(proportions: Double?, in view: Rect? = nil) {
        guard !isReading, let (id, picture) = editor.selectedPicture, let item = editor.item(id),
            let place = PagePlacement(item)
        else { return }
        // This puts away what else has the canvas, and the pens. The handles of a selection would be in the way.
        tool = .select
        editor.selection = []
        geometry = nil
        let crop = picture.pageCrop
        var points = [0.25, 0.75].map { Point(x: crop.x + $0 * crop.width, y: crop.y + crop.height / 2) }
        if let view, !points.allSatisfy({ view.contains(place.toBoard($0)) }) {
            let seen = [-0.25, 0.25].map { place.toShown(view.center + Point(x: $0 * view.width, y: 0)) }
            if seen[0].distance(to: seen[1]) > 0 { points = seen }
        }
        let sound = proportions.flatMap { (1e-4...1e4).contains($0) ? $0 : nil }
        scaling = ScaleMarking(item: id, first: points[0], second: points[1], proportions: sound ?? place.aspect)
    }

    /// The points on the board, unless the picture has gone or been locked meanwhile.
    var scalePoints: (first: Point, second: Point)? {
        marked.map { ($1.toBoard($0.first), $1.toBoard($0.second)) }
    }

    /// How far apart the points are by the scale that the picture has, in meters.
    var markedLength: Double? {
        guard let (marking, _) = marked else { return nil }
        return scaleNow?.meters(from: marking.first, to: marking.second)
    }

    /// The same in words, without the unit.
    func markedText(in unit: BoardScale.Unit, locale: Locale = .current) -> String {
        guard var scale = scaleNow, let points = scalePoints, let meters = markedLength else { return "" }
        scale.unit = unit
        return scale.number(meters, meters / max(points.first.distance(to: points.second), 1e-9), locale)
    }

    /// The unit that the picture is measured in, or else the board.
    var markedUnit: BoardScale.Unit? {
        scaleNow?.unit ?? editor.board.scale.flatMap { $0.unit == .points ? nil : $0.unit }
    }

    /// Whether the points can be so many meters apart.
    func canFinishScaling(meters: Double) -> Bool {
        marked?.marking.scale(meters: meters, .meters, bar: nil) != nil
    }

    /// Gives the picture the scale at which the points are so many meters apart, as one step, and selects it again.
    func finishScaling(meters: Double, unit: BoardScale.Unit) {
        guard let (marking, _) = marked,
            let scale = marking.scale(meters: meters, unit, bar: scaleNow?.bar)
        else { return }
        editor.setPictureScale(scale, of: marking.item)
        cancelScaling()
    }

    func cancelScaling() {
        guard let marking = scaling else { return }
        scaling = nil
        if editor.item(marking.item) != nil { editor.selection = [marking.item] }
    }

    /// `shift` is in board units.
    func moveScalePoint(_ mark: ScaleMarking.Mark, by shift: Point) {
        guard let (marking, place) = marked else { return }
        put(mark, at: place.toBoard(marking[mark]) + shift, place)
    }

    // MARK: Touching

    /// Takes every press while the points are on the canvas: one of them, or else the board, to scroll it.
    internal func beginMarking(at view: Point, by presser: Presser) -> Bool {
        guard let (marking, place) = marked else { return false }
        func far(_ mark: ScaleMarking.Mark) -> Double {
            viewport.toView(place.toBoard(marking[mark])).distance(to: view)
        }
        let mark = far(.first) <= far(.second) ? ScaleMarking.Mark.first : .second
        if far(mark) <= presser.slop {
            drag = .mark(
                ScaleDrag(mark: mark, start: viewport.toBoard(view), place: place.toBoard(marking[mark])))
        } else {
            drag = .pan(last: view)
        }
        return true
    }

    internal func dragMark(_ held: ScaleDrag, to p: Point) {
        guard let (_, place) = marked else { return }
        // Not where the finger is, which seldom lands on the very middle.
        put(held.mark, at: held.place + (p - held.start), place)
    }

    internal var isMarkingScale: Bool { marked != nil }

    private var marked: (marking: ScaleMarking, place: PagePlacement)? {
        guard let scaling, let item = editor.item(scaling.item), editor.board.isEditable(item),
            let place = PagePlacement(item)
        else { return nil }
        return (scaling, place)
    }

    private var scaleNow: PictureScale? {
        guard let scaling, case .picture(let picture) = editor.item(scaling.item)?.content else { return nil }
        return picture.scale
    }

    private func put(_ mark: ScaleMarking.Mark, at p: Point, _ place: PagePlacement) {
        scaling?[mark] = place.toShown(p)
    }
}

extension PagePlacement {
    /// Where a place on the source is on the board.
    func toBoard(_ p: Point) -> Point { turned(upright(Rect(p, p)).center) }

    /// The place on the source under a point of the board, or the nearest that can be seen.
    func toShown(_ p: Point) -> Point {
        let (own, box) = (toPage(p), visibleSource)
        return Point(x: min(max(own.x, box.minX), box.maxX), y: min(max(own.y, box.minY), box.maxY))
    }
}
