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

    private var name: String { session.outline.name(of: row.id) }

    var body: some View {
        HStack(spacing: 4) {
            if session.renaming == row.id {
                mark
                OutlineNameField(session: session, id: row.id, focus: focus).id(row.id)
            } else {
                mark.accessibilityHidden(true)
                words
            }
        }
        .padding(.leading, session.query.isEmpty ? Self.step * Double(min(row.depth, Self.deepest)) : 0)
        .listRowInsets(EdgeInsets(top: 0, leading: 8, bottom: 0, trailing: 8))
        .contextMenu { menu }
    }

    /// Opens and closes what is inside. The chevron is small, but all of the square answers.
    @ViewBuilder private var mark: some View {
        if canOpen {
            Button {
                session.setOpen(row.id, !isOpen)
            } label: {
                picture
            }
            .buttonStyle(.plain)
        } else {
            picture
        }
    }

    private var isOpen: Bool { session.isOpen(row) }
    private var canOpen: Bool { row.hasRowsInside && session.query.isEmpty }

    /// The row says all of this in words.
    private var picture: some View {
        HStack(spacing: 2) {
            Image(systemName: "chevron.right")
                .font(.caption2)
                .rotationEffect(.degrees(isOpen ? 90 : 0))
                .opacity(canOpen ? 1 : 0)
                .accessibilityHidden(true)
            Image(systemName: icon).foregroundStyle(.secondary).imageScale(.small).accessibilityHidden(true)
        }
        .hitTarget()
    }

    private var words: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(name).fontWeight(row.kind == .frame ? .semibold : .regular).lineLimit(2)
            if !caption.isEmpty { Text(caption).font(.caption).foregroundStyle(.secondary).lineLimit(3) }
        }
        .frame(maxWidth: .infinity, minHeight: HitTarget.side, alignment: .leading)
        .contentShape(.rect)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(session.outline.spoken(row))
        .accessibilityValue(state)
        .accessibilityAddTraits(row.kind == .frame ? .isHeader : [])
        .accessibilityActions { rowActions }
        .accessibilityIdentifier("outlineRow")
    }

    private var caption: String {
        let own = session.outline.caption(of: row)
        guard !session.query.isEmpty, let frame = session.outline.frame(around: row.id) else { return own }
        return [own, "in \(session.outline.name(of: frame))"].filter { !$0.isEmpty }.joined(separator: ", ")
    }

    /// How deep it is and whether it is open, which only the eye can see otherwise.
    private var state: String {
        guard session.query.isEmpty else { return "" }
        let level = "level \(row.depth + 1)"
        return canOpen ? "\(isOpen ? "expanded" : "collapsed"), \(level)" : level
    }

    private var icon: String {
        switch row.kind {
        case .frame: return ToolChoice.frame.icon
        case .group: return "rectangle.3.group"
        case .line, .item: break
        }
        return switch session.outline.item(row.id)?.content {
        case .connector(let line): line.start.arrow || line.end.arrow ? ToolChoice.arrow.icon : ToolChoice.line.icon
        case .sticky: ToolChoice.sticky.icon
        case .text: ToolChoice.text.icon
        case .ink: "scribble"
        case .picture: "photo"
        case .table: "tablecells"
        case .link: "link"
        case .file: "paperclip"
        case .board: "rectangle.on.rectangle"
        case .shape, nil: "square.on.circle"
        }
    }

    // MARK: Actions

    @ViewBuilder private var rowActions: some View {
        if canOpen { Button(isOpen ? "Collapse" : "Expand") { session.setOpen(row.id, !isOpen) } }
        menu
    }

    /// The commands work on the row in hand, so this row is taken in hand first.
    @ViewBuilder private var menu: some View {
        let actions = OutlineActions(board: board)
        if session.words(of: row.id) != nil {
            Button("Rename", systemImage: "pencil") { session.beginRenaming(row.id) }
        }
        ForEach(ReadingStep.allCases, id: \.self) { step in
            Button(
                step == .earlier ? "Move Earlier" : "Move Later",
                systemImage: step == .earlier ? "arrow.up" : "arrow.down"
            ) {
                take()
                actions.move(step)
            }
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

    private func take() { if session.chosen != row.id { session.choose(row.id) } }
}

/// The words of a row while they are typed. They are kept when the field is left, as one step to undo.
private struct OutlineNameField: View {
    let session: OutlineSession
    let id: UUID
    let focus: FocusState<OutlineField?>.Binding
    @State private var text = ""
    /// Set when the words are to be left as they were.
    @State private var isCancelled = false

    var body: some View {
        HStack(spacing: 4) {
            TextField("Name", text: $text, axis: .vertical)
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
            text = session.words(of: id) ?? ""
            focus.wrappedValue = .name
        }
        .onChange(of: focus.wrappedValue) { old, now in if old == .name, now != .name { session.endRenaming() } }
        .onDisappear { if !isCancelled { session.rename(id, to: text) } }
    }
}
