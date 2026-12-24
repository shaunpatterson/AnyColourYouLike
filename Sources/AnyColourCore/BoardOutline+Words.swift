import Foundation

/// What the rows of an outline say.
public extension BoardOutline {
    /// Longer names are cut: they are read out, and there may be many in one sentence.
    private static let nameLimit = 120
    /// How many items at the ends of lines are named before the rest are counted.
    private static let namedLimit = 5

    /// The words of an item on one line, or else what kind of thing it is.
    func name(of id: UUID) -> String {
        guard let item = item(id) else { return row(id)?.kind == .group ? "Group" : "" }
        let line = said(by: item)
        return line.isEmpty ? item.kindName : line
    }

    /// What kind of thing the row is.
    func kindName(of id: UUID) -> String { item(id)?.kindName ?? "Group" }

    private func said(by item: Item) -> String {
        if hidden.contains(item.id) { return "" }
        if item.isContainer { return FrameTitle.text(of: item) }
        var text = item.ownWords ?? item.text
        if case .link(let card) = item.content, text.isEmpty { text = card.url }
        // Only as much as can be shown, because a note may hold a whole letter.
        let typed = Self.line(text.prefix(4 * Self.nameLimit))
        let written = words[item.id]?.prefix(4 * Self.nameLimit) ?? ""
        if typed.isEmpty { return Self.line(written) }
        return item.isNote && !written.isEmpty ? Self.line("\(typed) \(written)") : typed
    }

    private static func line(_ text: some StringProtocol) -> String {
        let words = text.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        return words.count > nameLimit ? "\(words.prefix(nameLimit))…" : words
    }

    /// Where the lines of an item lead: "leads to Approval, comes from Idea". Empty when it has none.
    func connections(of id: UUID) -> String { connections(of: id) { _ in true } }

    internal func connections(of id: UUID, where counts: (Link) -> Bool) -> String {
        guard let links = links[id]?.filter(counts) else { return "" }
        return Link.Way.allCases.compactMap { way in
            let there = links.filter { $0.way == way }
            guard !there.isEmpty else { return nil }
            return "\(way.words) \(names(of: there))"
        }
        .joined(separator: ", ")
    }

    private func names(of links: [Link]) -> String {
        let named = links.prefix(Self.namedLimit).map { link in
            let label = item(link.line).map(said) ?? ""
            return label.isEmpty ? name(of: link.item) : "\(name(of: link.item)) (\(label))"
        }
        let rest = links.count - named.count
        if rest > 0 { return "\(named.joined(separator: ", ")) and \(rest) more" }
        guard let last = named.last, named.count > 1 else { return named.joined() }
        return "\(named.dropLast().joined(separator: ", ")) and \(last)"
    }

    /// Where a line goes: "from Budget to Approval". Empty for one that is attached to nothing.
    func route(of id: UUID) -> String {
        guard case .connector(let line) = item(id)?.content else { return "" }
        let (start, end) = (line.start.item.flatMap(attached), line.end.item.flatMap(attached))
        if let start, let end, line.start.arrow == line.end.arrow {
            return "between \(name(of: start)) and \(name(of: end))"
        }
        let isBackwards = line.start.arrow && !line.end.arrow
        let (from, to) = isBackwards ? (end, start) : (start, end)
        return [from.map { "from \(name(of: $0))" }, to.map { "to \(name(of: $0))" }].compactMap(\.self)
            .joined(separator: " ")
    }

    private func attached(_ id: UUID) -> UUID? { item(id)?.isConnector == false ? id : nil }

    /// The second line of a row: where lines lead, or how much is inside.
    func caption(of row: Row) -> String {
        let count = row.itemCount == 0 ? "" : row.itemCount == 1 ? "1 item" : "\(row.itemCount) items"
        return switch row.kind {
        case .line: route(of: row.id)
        case .group: count
        case .frame, .item: [count, connections(of: row.id)].filter { !$0.isEmpty }.joined(separator: ", ")
        }
    }

    /// The row as it is read out: "Budget, Sticky note, leads to Approval".
    func spoken(_ row: Row) -> String {
        let (name, kind) = (name(of: row.id), kindName(of: row.id))
        return [name, name == kind ? "" : kind, caption(of: row)].filter { !$0.isEmpty }.joined(separator: ", ")
    }

    /// The rows whose words, or comment, contain `query`.
    func matches(_ query: String) -> [Row] {
        rows.filter { row in
            guard let item = row.position.map({ board.items[$0] }), !hidden.contains(item.id) else { return false }
            return [item.isContainer ? FrameTitle.text(of: item) : item.text, words[item.id], item.meta.comment]
                .contains { $0?.localizedCaseInsensitiveContains(query) == true }
        }
    }
}

private extension BoardOutline.Link.Way {
    var words: String {
        switch self {
        case .leadsTo: "leads to"
        case .comesFrom: "comes from"
        case .joins: "is connected to"
        }
    }
}
