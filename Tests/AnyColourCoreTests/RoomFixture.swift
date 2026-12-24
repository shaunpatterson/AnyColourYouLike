import Foundation

@testable import AnyColourCore

/// A board with Make Room chosen, whose view and board coordinates are the same.
struct RoomFixture {
    let f = FrameFixture()
    let c: CanvasController
    var editor: Editor { f.editor }

    init() {
        f.editor.selection = [f.frame]
        f.editor.delete()
        c = CanvasController(editor: f.editor)
    }

    /// Drags as a finger does, a little at a time.
    func drag(_ places: Point...) {
        if c.tool != .room { c.tool = .room }
        c.pointerDown(at: places[0], time: 0)
        for (from, to) in zip(places, places.dropFirst()) {
            for share in [0.05, 0.3, 0.7, 1] {
                c.pointerMoved(
                    to: at(from.x + (to.x - from.x) * share, from.y + (to.y - from.y) * share), time: 0)
            }
        }
        c.pointerUp(at: places[places.count - 1], time: 1)
    }

    /// From `y` down by `distance`, or up.
    func down(_ distance: Double, from y: Double) { drag(at(-500, y), at(-500, y + distance)) }

    func lock(_ ids: UUID...) {
        editor.selection = Set(ids)
        editor.setLocked(true)
        editor.selection = []
    }

    func group(_ ids: UUID...) {
        editor.selection = Set(ids)
        editor.group()
        editor.selection = []
    }

    func ink(_ points: Point...) -> UUID { editor.insert(.ink([pen(points)])) }

    func line(_ id: UUID) throws -> Connector {
        guard case .connector(let line) = editor.item(id)?.content else { throw CocoaError(.featureUnsupported) }
        return line
    }

    func page(at corner: Point) -> UUID { editor.addPage(.a4, sideways: false, ruling: .lined, at: corner) }
}
