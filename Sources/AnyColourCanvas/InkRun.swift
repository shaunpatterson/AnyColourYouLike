import AnyColourCore
import Foundation

/// Drawings next to each other in the stack. Where their strokes cross they may mix, so PencilKit has to draw them
/// together.
struct InkRun {
    struct Part {
        var id: UUID
        var strokes: [Stroke]
        var extent: Rect
    }

    var parts: [Part]

    /// The run in groups that do not touch each other. They look the same drawn apart, and then a change to one does
    /// not mean drawing the others again.
    var separated: [Self] {
        guard parts.count > 1 else { return [self] }
        var group = Array(parts.indices)
        func leader(_ i: Int) -> Int {
            var i = i
            while group[i] != i {
                group[i] = group[group[i]]
                i = group[i]
            }
            return i
        }
        // From left to right, comparing each only with those not yet passed.
        var open: [Int] = []
        for i in parts.indices.sorted(by: { parts[$0].extent.minX < parts[$1].extent.minX }) {
            let extent = parts[i].extent
            open.removeAll { parts[$0].extent.maxX < extent.minX }
            for other in open where parts[other].extent.intersects(extent) {
                let (a, b) = (leader(i), leader(other))
                group[max(a, b)] = min(a, b)
            }
            open.append(i)
        }
        var members: [Int: [Part]] = [:]
        for i in parts.indices { members[leader(i), default: []].append(parts[i]) }
        return members.sorted { $0.key < $1.key }.map { Self(parts: $0.value) }
    }
}
