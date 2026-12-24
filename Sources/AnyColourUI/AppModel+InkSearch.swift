import AnyColourCanvas
import AnyColourCore
import Foundation
import Observation

/// What handwriting says, read as it is needed and remembered while the app runs.
@MainActor
@Observable
final class InkText {
    /// What each drawing, and each page of a PDF, on the open board says.
    var drawings: [UUID: String] = [:]
    /// The handwriting on each searched board, as it was when last modified.
    @ObservationIgnored var boards: [UUID: (modified: Date, text: String)] = [:]
    /// Reads the boards that are new to the library search, or have changed.
    @ObservationIgnored var indexing: Task<Void, Never>?
    /// Readings by a fingerprint of the ink, so that unchanged ink is not read again.
    @ObservationIgnored private var readings: [Int: String] = [:]
    /// Replaced in tests to count the readings.
    @ObservationIgnored var recognize: @MainActor ([Stroke]) async throws -> String = {
        try await Handwriting.recognize($0)
    }

    /// Everything is read again, because the reader has learnt something.
    func forget() {
        readings = [:]
        boards = [:]
    }

    func known(_ strokes: [Stroke]) -> String? { readings[Self.fingerprint(strokes)] }

    /// The words in the ink, on one line, or `nil` if it could not be read this time.
    func read(_ strokes: [Stroke]) async -> String? {
        let key = Self.fingerprint(strokes)
        if let text = readings[key] { return text }
        guard let text = try? await recognize(strokes) else { return nil }
        let line = text.replacingOccurrences(of: "\n", with: " ")
        readings[key] = line
        return line
    }

    /// Covers what changes the writing. Colour, and moving the drawing as a whole, do not.
    private static func fingerprint(_ strokes: [Stroke]) -> Int {
        var hasher = Hasher()
        let origin = strokes.first?.transform ?? .identity
        for stroke in strokes {
            let t = stroke.transform
            for value in [t.a, t.b, t.c, t.d] { hasher.combine(value) }
            hasher.combine(((t.tx - origin.tx) * 16).rounded())
            hasher.combine(((t.ty - origin.ty) * 16).rounded())
            hasher.combine(stroke.points.count)
            for p in stroke.points {
                hasher.combine(p.x)
                hasher.combine(p.y)
                hasher.combine(p.width)
            }
            for element in stroke.mask?.elements ?? [] { hasher.combine(element.coordinates) }
        }
        return hasher.finalize()
    }
}

extension AppModel {
    /// Visible items matching `query` by their text, comment, handwriting or PDF page, front to back.
    func find(_ query: String) -> [Item] {
        guard let editor, !query.isEmpty else { return [] }
        let typed = Set(editor.find(query).map(\.id))
        return editor.board.visibleItems.reversed().filter { item in
            typed.contains(item.id) || inkText.drawings[item.id]?.localizedCaseInsensitiveContains(query) == true
        }
    }

    /// Reads the drawings and PDF pages on the open board for `find`. Cancel it when the board changes.
    func readHandwriting() async {
        guard let editor else { return }
        var drawings: [UUID: String] = [:]
        var unread: [(id: UUID, strokes: [Stroke])] = []
        for item in editor.board.visibleItems {
            guard case .ink(let strokes) = item.content else { continue }
            if let text = inkText.known(strokes) {
                drawings[item.id] = text
            } else {
                unread.append((item.id, strokes))
            }
        }
        drawings.merge(await words(onPagesOf: editor.board, named: editor.board.id)) { ink, _ in ink }
        if Task.isCancelled { return }
        inkText.drawings = drawings
        for (id, strokes) in unread {
            let text = await inkText.read(strokes)
            if Task.isCancelled { return }
            inkText.drawings[id] = text
        }
    }

    /// Boards whose title, tags, text, handwriting or PDF pages contain `query`. The last two come from an index
    /// filled in the background, so that typing does not read the ink of every board again.
    func searchBoards(_ query: String) async -> [BoardInfo] {
        let typed = Set(await library.search(query).map(\.id))
        let live = await library.boards()
        indexHandwriting(live)
        return live.filter { info in
            typed.contains(info.id)
                || info.locked != true
                    && inkText.boards[info.id]?.text.localizedCaseInsensitiveContains(query) == true
        }
    }

    private func indexHandwriting(_ live: [BoardInfo]) {
        guard inkText.indexing == nil else { return }
        let stale = live.filter { $0.locked != true && inkText.boards[$0.id]?.modified != $0.modified }
        guard !stale.isEmpty else { return }
        inkText.indexing = Task {
            for info in stale { await index(info) }
            inkText.indexing = nil
            if !query.isEmpty { await refresh() }
        }
    }

    private func index(_ info: BoardInfo) async {
        // A board that cannot be loaded has no handwriting to find until it changes.
        guard let board = try? await library.store(for: info.id).load() else {
            inkText.boards[info.id] = (info.modified, "")
            return
        }
        var lines = Array(await words(onPagesOf: board, named: info.id).values)
        for case .ink(let strokes) in board.items.map(\.content) {
            if let text = await inkText.read(strokes) { lines.append(text) }
        }
        inkText.boards[info.id] = (info.modified, lines.joined(separator: "\n"))
    }
}
