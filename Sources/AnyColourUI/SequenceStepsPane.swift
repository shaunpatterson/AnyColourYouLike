import AnyColourCore
import SwiftUI

/// What in the builder has the keys.
enum SequenceField: Hashable { case newPeople, newWords, step(UUID) }

extension EnvironmentValues {
    /// Whether words go below the arrow they belong to, as there is no room beside it.
    @Entry var isTight = false
}

/// An arrow, and what is said with it.
struct SequenceLine<Arrow: View, Words: View>: View {
    @Environment(\.isTight) private var isTight
    @ViewBuilder let arrow: Arrow
    @ViewBuilder let words: Words

    var body: some View {
        let layout =
            isTight
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0)) : AnyLayout(HStackLayout(spacing: 6))
        layout {
            HStack(spacing: 6) { arrow }
            HStack(spacing: 6) { words }.frame(minHeight: HitTarget.side)
        }
    }
}

/// Who takes part and what happens, as a list to add to, change and put in order.
struct SequenceStepsPane: View {
    let session: SequenceSession
    @State private var names = ""
    @FocusState private var focus: SequenceField?

    var body: some View {
        ScrollViewReader { scroll in
            List {
                if !session.canBuild { problem }
                if let hand = session.request.known?.byHand, !hand.isEmpty {
                    SequenceHandwork(session: session, hand: hand)
                }
                heading
                people
                if !session.diagram.participants.isEmpty { steps }
            }
            .environment(\.defaultMinListRowHeight, HitTarget.side)
            #if os(iOS)
                // Handles to drag by are there from the start.
                .environment(\.editMode, .constant(.active))
            #endif
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if !session.diagram.participants.isEmpty {
                    SequenceComposer(session: session, focus: $focus).disabled(!session.canBuild)
                }
            }
            .onChange(of: session.cursor) { _, id in if let id { withAnimation { scroll.scrollTo(id) } } }
            .onAppear {
                if session.diagram.isEmpty { focus = .newPeople }
                if let step = session.request.step { scroll.scrollTo(step, anchor: .center) }
            }
        }
    }

    private var problem: some View {
        Label(
            "\(session.errors.first?.text ?? "") Put that right in the text to go on here.",
            systemImage: "exclamationmark.triangle.fill"
        )
        .foregroundStyle(.red)
        .accessibilityIdentifier("sequenceBlocked")
    }

    private var heading: some View {
        TextField(
            "Title",
            text: Binding(
                get: { session.diagram.title },
                set: { title in session.change(in: "title") { $0.title = title.filter { !$0.isNewline } } }),
            prompt: Text("Title").foregroundStyle(.tertiary)
        )
        .labelsHidden()
        .font(.headline)
        .disabled(!session.canBuild)
        .accessibilityIdentifier("sequenceTitle")
    }

    // MARK: People

    private var people: some View {
        Section("Who Takes Part") {
            ForEach(session.diagram.participants) { SequencePersonRow(session: session, person: $0) }
                .onMove { session.moveParticipant(from: $0, to: $1) }
            HStack {
                TextField(
                    "Add Participants", text: $names,
                    prompt: Text(session.diagram.isEmpty ? "Browser, Server, …" : "Add another").foregroundStyle(
                        .tertiary)
                )
                .labelsHidden()
                .focused($focus, equals: .newPeople)
                .onSubmit(addPeople)
                .submitLabel(.done)
                .accessibilityIdentifier("newParticipants")
                Button("Add Participants", systemImage: "plus.circle.fill", action: addPeople)
                    .buttonStyle(IconButtonStyle())
                    .disabled(names.allSatisfy(\.isWhitespace))
                    .accessibilityIdentifier("addParticipants")
            }
        }
        .disabled(!session.canBuild)
    }

    private func addPeople() {
        let isFirst = session.diagram.participants.count < 2
        guard session.addParticipants(names) else { return }
        names = ""
        // Several at once are most likely all of them.
        focus = isFirst && session.diagram.participants.count > 1 ? .newWords : .newPeople
    }

    // MARK: Steps

    private var steps: some View {
        Section("What Happens") {
            let depths = session.diagram.depths
            ForEach(Array(session.diagram.steps.enumerated()), id: \.element.id) { i, step in
                SequenceStepRow(session: session, step: step, number: i + 1, focus: $focus)
                    .padding(.leading, Double(min(depths[i], 5)) * 16)
                    .id(step.id)
                    .listRowBackground(step.id == session.request.step ? Color.accentColor.opacity(0.12) : nil)
            }
            .onMove { session.move(from: $0, to: $1) }
            if session.diagram.steps.isEmpty {
                Text("Nothing yet. Say below who does what first.").foregroundStyle(.secondary)
            }
        }
        .disabled(!session.canBuild)
    }
}

/// Says what was done to the diagram by hand, and offers to put it back.
private struct SequenceHandwork: View {
    @Bindable var session: SequenceSession
    let hand: SequenceOnBoard.ByHand

    var body: some View {
        Section {
            Toggle("Put Everything Back in Place", isOn: $session.isTidied).accessibilityIdentifier("sequenceTidy")
        } footer: {
            Text("\(hand.words) \(session.isTidied ? "That will be undone." : "That stays as it is.")")
                .accessibilityIdentifier("sequenceByHand")
        }
    }
}

/// The color and name of a participant.
private struct SequencePersonRow: View {
    let session: SequenceSession
    let person: SequenceDiagram.Participant

    var body: some View {
        HStack {
            SequenceDot(session: session, person: person.id)
            TextField("Name", text: name).labelsHidden().accessibilityIdentifier("participant-\(person.id)")
            Toggle("\(person.title) Is a Person", systemImage: person.isActor ? "person.fill" : "person", isOn: isActor)
                .toggleStyle(.button)
                .buttonStyle(.borderless)
                .labelStyle(.iconOnly)
                .hitTarget()
            Button(removal, systemImage: "minus.circle", role: .destructive) {
                session.change { $0.removeParticipant(person.id) }
            }
            .buttonStyle(IconButtonStyle())
            .accessibilityIdentifier("remove-\(person.id)")
        }
        .contextMenu {
            Button("Move Left", systemImage: "arrow.left") { move(-1) }
            Button("Move Right", systemImage: "arrow.right") { move(1) }
        }
        .accessibilityAction(named: "Move Left") { move(-1) }
        .accessibilityAction(named: "Move Right") { move(1) }
    }

    private func move(_ step: Int) { session.change { $0.moveParticipant(person.id, by: step) } }

    /// Says what goes along, which Undo brings back.
    private var removal: String {
        let count = session.diagram.stepCount(of: person.id)
        return "Remove \(person.title)" + (count == 0 ? "" : count == 1 ? " and 1 Step" : " and \(count) Steps")
    }

    private var name: Binding<String> {
        Binding {
            person.name
        } set: { name in
            change("name \(person.id)") { $0.name = name.filter { !$0.isNewline } }
        }
    }

    private var isActor: Binding<Bool> {
        Binding(get: { person.isActor }, set: { on in change(nil) { $0.isActor = on } })
    }

    private func change(_ place: String?, _ body: (inout SequenceDiagram.Participant) -> Void) {
        session.change(in: place) { diagram in
            if let i = diagram.participants.firstIndex(where: { $0.id == person.id }) { body(&diagram.participants[i]) }
        }
    }
}

struct SequenceDot: View {
    let session: SequenceSession
    let person: String

    var body: some View {
        let place = session.diagram.participants.firstIndex { $0.id == person } ?? 0
        Circle().fill(session.theme == .plain ? Color.primary : session.theme.color(of: place).color)
            .frame(width: 10, height: 10)
            .accessibilityHidden(true)
    }
}

/// Chooses a participant. All are as wide, so that what is said lines up below each other.
struct SequencePersonMenu: View {
    let title: String
    let session: SequenceSession
    @Binding var person: String

    private static let width = 84.0

    var body: some View {
        HStack(spacing: 4) {
            // Beside the menu: on a Mac its label shows nothing but words and symbols.
            SequenceDot(session: session, person: person)
            Menu {
                Picker(title, selection: $person) {
                    ForEach(session.diagram.participants) { Text($0.title).tag($0.id) }
                }
                .pickerStyle(.inline)
            } label: {
                Text(session.diagram.name(of: person)).lineLimit(1).truncationMode(.tail)
                    .frame(maxWidth: .infinity, minHeight: HitTarget.side, alignment: .leading)
                    .contentShape(.rect)
            }
            .menuStyle(.button)
            .buttonStyle(.borderless)
            .menuIndicator(.hidden)
            .frame(width: Self.width, alignment: .leading)
            .accessibilityLabel(title)
            .accessibilityValue(session.diagram.name(of: person))
        }
    }
}
