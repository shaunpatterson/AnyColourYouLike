import AnyColourCore
import SwiftUI

/// One row of the outline: what it says, and where its lines lead.
struct OutlineRowView: View {
    let board: BoardContext
    let session: OutlineSession
    let row: BoardOutline.Row
    let focus: FocusState<OutlineField?>.Binding

    private static let step = 14.0
    /// Deeper rows are not moved in further, or there would be no room for their words.
    private static let deepest = 6

    var body: some View {
        let look = OutlineRowLook(row, session)
        Group {
            if session.renaming == row.id {
                HStack(spacing: 4) {
                    OutlineRowMark(look: look) { session.setOpen(row.id, !look.isOpen) }
                    OutlineNameField(session: session, id: row.id, focus: focus).id(row.id)
                }
            } else {
                // Most changes to the board are to be seen in no more than one row.
                OutlineRowWords(board: board, session: session, id: row.id, look: look).equatable()
            }
        }
        .padding(.leading, session.query.isEmpty ? Self.step * Double(min(row.depth, Self.deepest)) : 0)
        .listRowInsets(EdgeInsets(top: 0, leading: 8, bottom: 0, trailing: 8))
    }
}

/// All there is to see and hear of a row.
@MainActor
private struct OutlineRowLook: Equatable {
    let name: String
    let caption: String
    let spoken: String
    let icon: String
    let isFrame: Bool
    let isOpen: Bool
    let canOpen: Bool
    let canRename: Bool
    /// Not while the board is only looked at.
    let canChange: Bool
    /// How deep it is and whether it is open, which only the eye can see otherwise.
    let state: String

    init(_ row: BoardOutline.Row, _ session: OutlineSession) {
        let (outline, isSearching) = (session.outline, !session.query.isEmpty)
        name = outline.name(of: row.id)
        spoken = outline.spoken(row)
        let place = isSearching ? outline.frame(around: row.id).map { "in \(outline.name(of: $0))" } : nil
        caption = [outline.caption(of: row), place ?? ""].filter { !$0.isEmpty }.joined(separator: ", ")
        icon = Self.icon(row, outline)
        isFrame = row.kind == .frame
        (isOpen, canOpen) = (session.isOpen(row), row.hasRowsInside && !isSearching)
        (canRename, canChange) = (session.canRename(row.id), !session.controller.isReading)
        let level = isSearching ? "" : "level \(row.depth + 1)"
        state = canOpen ? "\(isOpen ? "expanded" : "collapsed"), \(level)" : level
    }

    private static func icon(_ row: BoardOutline.Row, _ outline: BoardOutline) -> String {
        switch row.kind {
        case .frame: ToolChoice.frame.icon
        case .group: "rectangle.3.group"
        case .line: outline.kindName(of: row.id) == ToolChoice.line.title ? ToolChoice.line.icon : ToolChoice.arrow.icon
        case .item: icon(outline.item(row.id)?.content)
        }
    }

    private static func icon(_ content: Item.Content?) -> String {
        switch content {
        case .sticky: ToolChoice.sticky.icon
        case .text: ToolChoice.text.icon
        case .ink: "scribble"
        case .picture: "photo"
        case .table: "tablecells"
        case .link: "link"
        case .file: "paperclip"
        case .board: "rectangle.on.rectangle"
        case .shape(let shape) where shape.plot != nil: "chart.xyaxis.line"
        case .shape, .connector, nil: "square.on.circle"
        }
    }
}

/// Opens and closes what is inside. The chevron is small, but all of the square answers.
private struct OutlineRowMark: View {
    let look: OutlineRowLook
    let toggle: () -> Void

    var body: some View {
        if look.canOpen { Button(action: toggle) { picture }.buttonStyle(.plain) } else { picture }
    }

    /// The row says all of this in words.
    private var picture: some View {
        HStack(spacing: 2) {
            Image(systemName: "chevron.right")
                .font(.caption2)
                .rotationEffect(.degrees(look.isOpen ? 90 : 0))
                .opacity(look.canOpen ? 1 : 0)
                .accessibilityHidden(true)
            Image(systemName: look.icon).foregroundStyle(.secondary).imageScale(.small).accessibilityHidden(true)
        }
        .hitTarget()
    }
}

private struct OutlineRowWords: View, @MainActor Equatable {
    let board: BoardContext
    let session: OutlineSession
    let id: UUID
    let look: OutlineRowLook

    private var actions: OutlineActions { OutlineActions(board: board) }

    static func == (a: Self, b: Self) -> Bool { a.id == b.id && a.look == b.look && a.session === b.session }

    var body: some View {
        HStack(spacing: 4) {
            OutlineRowMark(look: look, toggle: toggle).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 0) {
                Text(look.name).fontWeight(look.isFrame ? .semibold : .regular).lineLimit(2)
                if !look.caption.isEmpty {
                    Text(look.caption).font(.caption).foregroundStyle(.secondary).lineLimit(3)
                }
            }
            .padding(.vertical, 2)
            .frame(maxWidth: .infinity, minHeight: HitTarget.side, alignment: .leading)
            .contentShape(.rect)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(look.spoken)
            .accessibilityValue(look.state)
            .accessibilityAddTraits(look.isFrame ? .isHeader : [])
            .accessibilityActions {
                if look.canOpen { Button(look.isOpen ? "Collapse" : "Expand", action: toggle) }
                if look.canChange { menu }
            }
            .accessibilityIdentifier("outlineRow")
        }
        .contextMenu { if look.canChange { menu } }
    }

    private func toggle() { session.setOpen(id, !look.isOpen) }

    /// The commands work on the row in hand, so this row is taken in hand first.
    @ViewBuilder private var menu: some View {
        if look.canRename { Button("Rename", systemImage: "pencil") { session.beginRenaming(id) } }
        Button("Move Earlier", systemImage: "arrow.up") {
            take()
            actions.move(.earlier)
        }
        Button("Move Later", systemImage: "arrow.down") {
            take()
            actions.move(.later)
        }
        Button("Move to Frame…", systemImage: ToolChoice.frame.icon) {
            take()
            actions.moveToFrame()
        }
        Button("Connect to…", systemImage: "arrow.right.square") {
            take()
            actions.connect()
        }
        Button("Delete", systemImage: "trash", role: .destructive) {
            take()
            session.delete()
        }
    }

    private func take() { if session.chosen != id { session.choose(id) } }
}

/// The words of a row while they are typed. They are kept when the field is left, as one step to undo.
private struct OutlineNameField: View {
    let session: OutlineSession
    let id: UUID
    let focus: FocusState<OutlineField?>.Binding
    @State private var text: String
    /// All of it at first, so that a new name can be typed over the old.
    @State private var selection: TextSelection?
    /// Set when the words are to be left as they were.
    @State private var isCancelled = false

    init(session: OutlineSession, id: UUID, focus: FocusState<OutlineField?>.Binding) {
        (self.session, self.id, self.focus) = (session, id, focus)
        _text = State(initialValue: session.words(of: id) ?? "")
    }

    var body: some View {
        HStack(spacing: 4) {
            TextField("Name", text: $text, selection: $selection, axis: .vertical)
                .textFieldStyle(.roundedBorder)
                .focused(focus, equals: .name)
                .onSubmit { session.endRenaming() }
                .onKeyPress(.escape) {
                    isCancelled = true
                    session.endRenaming()
                    return .handled
                }
                .accessibilityIdentifier("outlineName")
            // On iPad, Return begins a new line.
            Button("Done", systemImage: "checkmark") { session.endRenaming() }
                .buttonStyle(IconButtonStyle())
                .accessibilityIdentifier("outlineNameDone")
        }
        .frame(minHeight: HitTarget.side)
        .onAppear {
            selection = TextSelection(range: text.startIndex..<text.endIndex)
            focus.wrappedValue = .name
        }
        .onChange(of: focus.wrappedValue) { old, now in if old == .name, now != .name { leave(for: now) } }
        .onDisappear { if !isCancelled { session.rename(id, to: text) } }
    }

    private func leave(for next: OutlineField?) {
        #if os(iOS)
            // The list takes the focus once it has selected a new row, which is the one being named. Touching another
            // row ends the naming by itself.
            if next == .rows, session.renaming == id {
                focus.wrappedValue = .name
                return
            }
        #endif
        session.endRenaming()
    }
}
