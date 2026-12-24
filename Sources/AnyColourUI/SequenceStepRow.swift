import AnyColourCore
import SwiftUI

/// One step of a sequence diagram, to change where it stands.
struct SequenceStepRow: View {
    let session: SequenceSession
    let step: SequenceDiagram.Step
    let number: Int
    let focus: FocusState<SequenceField?>.Binding

    var body: some View {
        HStack(spacing: 6) {
            content
            menu
        }
        .contextMenu { items }
        .accessibilityAction(named: "Move Up") { move(earlier: true) }
        .accessibilityAction(named: "Move Down") { move(earlier: false) }
    }

    @ViewBuilder private var content: some View {
        switch step.kind {
        case .message(let message):
            SequenceLine {
                SequencePersonMenu(
                    title: "From", session: session,
                    person: binding(message.from) { from in with(message) { $0.from = from } })
                SequenceArrowMenu(message: message) { set(.message($0)) }
                SequencePersonMenu(
                    title: "To", session: session, person: binding(message.to) { to in with(message) { $0.to = to } })
            } words: {
                words(message.words, "What is said") { words in with(message) { $0.words = words } }
            }
        case .note(let note):
            SequenceLine {
                SequenceNoteMenu(session: session, note: note) { set(.note($0)) }
            } words: {
                words(note.words, "What to remember") { words in
                    var next = note
                    next.words = words
                    return .note(next)
                }
            }
        case .open(let block, let about):
            Text(block.word).fontWeight(.semibold).fixedSize()
            words(about, block.prompt) { .open(block, words: $0) }
        case .branch(let about):
            Text(branchWord).fontWeight(.semibold).fixedSize()
            words(about, "when…") { .branch(words: $0) }
        case .close: quiet("End of “\(openerWord)”")
        case .activate(let id): quiet("\(session.diagram.name(of: id)) begins to be busy")
        case .deactivate(let id): quiet("\(session.diagram.name(of: id)) is no longer busy")
        case .aside(let line): quiet(line)
        }
    }

    private func quiet(_ words: String) -> some View {
        Text(words).foregroundStyle(.secondary).lineLimit(1).frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: Changing it

    private typealias Kind = SequenceDiagram.Step.Kind

    private func set(_ kind: SequenceDiagram.Step.Kind) { session.set(kind, of: step.id, typing: false) }

    private func with(
        _ message: SequenceDiagram.Message, _ change: (inout SequenceDiagram.Message) -> Void
    ) -> Kind {
        var next = message
        change(&next)
        return .message(next)
    }

    private func binding(_ value: String, _ kind: @escaping (String) -> Kind) -> Binding<String> {
        Binding(get: { value }, set: { set(kind($0)) })
    }

    private func words(_ value: String, _ prompt: String, _ kind: @escaping (String) -> Kind) -> some View {
        TextField(
            "Step \(number)",
            text: Binding(get: { value }, set: { session.set(kind($0), of: step.id, typing: true) }),
            prompt: Text(prompt).foregroundStyle(.tertiary), axis: .vertical
        )
        .labelsHidden()
        .lineLimit(1...3)
        .focused(focus, equals: .step(step.id))
        .onKeyPress(keys: [.upArrow, .downArrow]) { press in
            guard press.modifiers.contains([.command, .option]) else { return .ignored }
            move(earlier: press.key == .upArrow)
            return .handled
        }
        .accessibilityIdentifier("stepWords\(number)")
    }

    private func move(earlier: Bool) {
        let hasMoved = session.move(step.id, earlier: earlier)
        AccessibilityNotification.Announcement(
            hasMoved ? "Now step \((session.diagram.place(of: step.id) ?? 0) + 1)" : "It cannot go there"
        ).post()
    }

    // MARK: Its menu

    private var opener: SequenceDiagram.Block? {
        guard let place = session.diagram.place(of: step.id), let around = session.diagram.opener(around: place),
            case .open(let block, _) = session.diagram.steps[around].kind
        else { return nil }
        return block
    }

    private var openerWord: String { opener?.word ?? "" }
    private var branchWord: String { opener?.branchWord ?? "" }

    private var menu: some View {
        Menu("Change Step \(number)", systemImage: "ellipsis") { items }
            .labelStyle(.iconOnly)
            .menuStyle(.button)
            .buttonStyle(.borderless)
            .menuIndicator(.hidden)
            .hitTarget()
            .fixedSize()
            .accessibilityIdentifier("stepMenu\(number)")
    }

    @ViewBuilder private var items: some View {
        Button("Move Up", systemImage: "arrow.up") { move(earlier: true) }
        Button("Move Down", systemImage: "arrow.down") { move(earlier: false) }
        Button("Add Next Step Here", systemImage: "text.insert") {
            session.goOn(after: step.id)
            focus.wrappedValue = .newWords
        }
        if canWrap {
            Menu("Put in a Block", systemImage: "rectangle.dashed") {
                ForEach(SequenceDiagram.Block.offered, id: \.self) { block in
                    Button("\(block.word) (\(block.rawValue))") { session.change { $0.wrap(step.id, in: block) } }
                }
            }
        }
        if case .close = step.kind {
            // Goes with what opens it.
        } else {
            Button(isBlock ? "Take Block Away, Keep Steps" : "Delete", systemImage: "trash", role: .destructive) {
                session.remove(step.id)
            }
        }
    }

    private var isBlock: Bool { if case .open = step.kind { true } else { false } }

    private var canWrap: Bool {
        switch step.kind {
        case .close, .branch, .aside: false
        default: true
        }
    }
}

extension SequenceDiagram.Block {
    /// Those a person can add. A shade is only read.
    static let offered: [Self] = [.loop, .alt, .opt, .par, .critical, .break]

    /// What to write beside it.
    var prompt: String {
        switch self {
        case .loop: "how often, or until when"
        case .alt, .opt, .break: "when…"
        case .par: "the first thing"
        case .critical: "what must not fail"
        case .rect: "color"
        }
    }
}
