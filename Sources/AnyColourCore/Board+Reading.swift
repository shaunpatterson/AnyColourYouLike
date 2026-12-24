import Foundation

package extension Board {
    /// The drawings and pictures on show, which hold words that nobody typed. What is written on a note is one drawing
    /// under the identifier of the note, upright however the note is turned.
    var unread: [Item] {
        let notes = Set(items.lazy.filter { $0.isNote && self.isVisible($0) }.map(\.id))
        var written: [UUID: [Stroke]] = [:]
        var folded: Set<Int> = []
        for (note, places) in writing where notes.contains(note) {
            written[note] = places.flatMap { i -> [Stroke] in
                guard case .ink(let strokes) = items[i].content, isVisible(items[i]) else { return [] }
                folded.insert(i)
                return strokes
            }
        }
        return items.indices.compactMap { i in
            let item = items[i]
            guard isVisible(item), !folded.contains(i) else { return nil }
            switch item.content {
            case .ink, .picture: return item
            case .sticky:
                guard var strokes = written[item.id], !strokes.isEmpty else { return nil }
                if item.rotation != 0 {
                    for n in strokes.indices { strokes[n].rotate(by: -item.rotation, around: item.frame.center) }
                }
                return Item(id: item.id, content: .ink(strokes))
            default: return nil
            }
        }
    }
}
