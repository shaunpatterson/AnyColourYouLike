import AnyColourCore
import SwiftUI

/// The list of commands and their keys, and the one that is getting a new key.
@MainActor
@Observable
final class KeysSession {
    struct Row: Identifiable {
        let key: CommandKey
        /// The menu it is in.
        let place: String

        nonisolated let id: String
        let entry: CommandSearch.Entry

        init(_ key: CommandKey, title: String, place: String) {
            (self.key, self.place, id) = (key, place, key.name)
            entry = CommandSearch.Entry(
                title: key.name, words: "\(title) \(EverydayWords.words(for: title))", place: place)
        }
    }

    struct Group: Identifiable {
        let place: String
        let rows: [Row]

        var id: String { place }
    }

    #if os(macOS)
        private static let finderPlace = "Help menu"
    #else
        private static let finderPlace = "More button"
    #endif

    var query = ""
    private(set) var chosen: Row?
    /// Why the last keys pressed were not taken.
    private(set) var refusal: KeyRefusal?

    private let rows: [Row]
    private let commands: [KeyedCommand]
    private var store: KeyStore { .shared }

    init(board: BoardContext) {
        var found = FoundCommand.all(board).filter { $0.key.rule != .never }
            .map { Row($0.key, title: $0.title, place: $0.place.title) }
        for case .command(let finder) in ToolFinderItem(panels: board.panels, isLinking: false).entries {
            found.append(Row(finder.key(in: ""), title: finder.title, place: Self.finderPlace))
        }
        // Some commands come and go, and the key of one that is away can still be taken back.
        let names = Set(found.map(\.id))
        for name in KeyStore.shared.choices.all.keys.sorted() where !names.contains(name) {
            found.append(Row(CommandKey(name, nil), title: name, place: "Not in the menus now"))
        }
        rows = found
        commands = (found.map(\.key) + [.addChild, .addSibling]).map(\.command)
    }

    /// What there is to show, by menu.
    var groups: [Group] {
        let isAll = query.allSatisfy(\.isWhitespace)
        let found = isAll ? rows : CommandSearch.matches(query, in: rows.map(\.entry)).sorted().map { rows[$0] }
        var places: [String] = []
        for row in found where !places.contains(row.place) { places.append(row.place) }
        return places.map { place in Group(place: place, rows: found.filter { $0.place == place }) }
    }

    var isListening: Bool { store.isCapturing }
    var hasChoices: Bool { !store.choices.all.isEmpty }

    func key(of row: Row) -> Keystroke? { store.key(for: row.key) }
    func isChanged(_ row: Row) -> Bool { store.choices.all[row.id] != nil }

    /// The next keys pressed are for this command.
    func choose(_ row: Row) {
        (chosen, refusal, store.isCapturing) = (row, nil, true)
        say("Press the new keys for \(row.id). Press Escape to stop.")
    }

    func stop() { store.isCapturing = false }

    /// Takes what was pressed, and the other ways to write it. When it is refused, the next press may be better.
    func press(_ keys: [Keystroke]) {
        guard let chosen else { return }
        if keys == [Keystroke(.special(.escape))] {
            stop()
        } else {
            change { [commands] in $0.give(keys, to: chosen.key.command, among: commands) }
        }
    }

    func remove() {
        guard let chosen else { return }
        change {
            $0.remove(chosen.key.command)
            return nil
        }
    }

    func useDefault() {
        guard let chosen else { return }
        change { [commands] in $0.restore(chosen.key.command, among: commands) }
    }

    func restoreAll() {
        stop()
        (chosen, refusal) = (nil, nil)
        _ = store.change {
            $0.restoreAll()
            return nil
        }
        say("All shortcuts are back to their defaults.")
    }

    private func change(_ body: (inout KeyChoices) -> KeyRefusal?) {
        guard let chosen else { return }
        refusal = store.change(body)
        if let refusal {
            say(refusal.text(\.words))
        } else {
            stop()
            say(key(of: chosen).map { "\(chosen.id): \($0.words)" } ?? "\(chosen.id) has no shortcut.")
        }
    }

    private func say(_ words: String) { AccessibilityNotification.Announcement(words).post() }
}

extension KeyRefusal {
    /// With the keys as signs to look at, or as words to listen to.
    func text(_ name: (Keystroke) -> String) -> String {
        switch self {
        case .taken(let key, let command): "\(name(key)) is already used by “\(command)”."
        case .reserved(let key): "\(name(key)) is needed by the system or the canvas."
        case .unknown: "That key cannot be used for a shortcut."
        }
    }
}
