import AnyColourCore
import SwiftUI

/// Adds the next step, below the list and above the keyboard. Return adds a message and goes on to the next.
struct SequenceComposer: View {
    @Bindable var session: SequenceSession
    let focus: FocusState<SequenceField?>.Binding

    var body: some View {
        VStack(spacing: 4) {
            place
            SequenceLine {
                SequencePersonMenu(title: "Next From", session: session, person: $session.draft.from)
                    .accessibilityIdentifier("nextFrom")
                Button {
                    session.draft.isDashed.toggle()
                } label: {
                    SequenceArrowPicture(message: draft).hitTarget()
                }
                .buttonStyle(.borderless)
                .accessibilityLabel("Next Arrow")
                .accessibilityValue(session.draft.isDashed ? "Reply, dashed" : "Message, solid")
                .accessibilityIdentifier("nextArrow")
                SequencePersonMenu(title: "Next To", session: session, person: $session.draft.to)
                    .accessibilityIdentifier("nextTo")
            } words: {
                TextField("What Is Said", text: $session.draft.words, prompt: Text("What is said"))
                    .labelsHidden()
                    .textFieldStyle(.roundedBorder)
                    .focused(focus, equals: .newWords)
                    .onSubmit(submit)
                    .submitLabel(.next)
                    .accessibilityIdentifier("nextWords")
                Button("Add Message", systemImage: "plus.circle.fill", action: add)
                    .buttonStyle(IconButtonStyle())
                    .accessibilityIdentifier("addMessage")
            }
            others
        }
        .padding(.horizontal)
        .padding(.vertical, 8)
        .background(.bar)
        .overlay(alignment: .top) { Divider() }
    }

    private var draft: SequenceDiagram.Message {
        .init(from: session.draft.from, to: session.draft.to, isDashed: session.draft.isDashed)
    }

    /// Return on an empty line adds nothing. The button does, for an arrow without words.
    private func submit() {
        if !session.draft.words.allSatisfy(\.isWhitespace) { session.addMessage() }
        focus.wrappedValue = .newWords
    }

    private func add() {
        session.addMessage()
        focus.wrappedValue = .newWords
    }

    /// Where the next step goes, when that is not simply last.
    @ViewBuilder private var place: some View {
        if let block = session.blockInUse {
            HStack {
                Text("Inside “\(block.block.word)”").font(.callout).foregroundStyle(.secondary)
                Spacer()
                if let word = block.block.branchWord {
                    Button("Add “\(word)”") { type(in: session.addBranch()) }.accessibilityIdentifier("addBranch")
                }
                Button("Go On After It") { session.leaveBlock() }.accessibilityIdentifier("leaveBlock")
            }
            .buttonStyle(.borderless)
            .frame(minHeight: HitTarget.side)
        }
    }

    private var others: some View {
        HStack(spacing: HitTarget.spacing) {
            Button("Note", systemImage: "note.text") { type(in: session.addNote()) }
                .accessibilityIdentifier("addNote")
            Menu("Block", systemImage: "rectangle.dashed") {
                ForEach(SequenceDiagram.Block.offered, id: \.self) { block in
                    Button("\(block.word) (\(block.rawValue))") { type(in: session.addBlock(block)) }
                }
            }
            .menuStyle(.button)
            .fixedSize()
            .accessibilityIdentifier("addBlock")
            Spacer()
        }
        .buttonStyle(.bordered)
        .frame(minHeight: HitTarget.side)
    }

    private func type(in id: UUID?) { if let id { focus.wrappedValue = .step(id) } }
}
