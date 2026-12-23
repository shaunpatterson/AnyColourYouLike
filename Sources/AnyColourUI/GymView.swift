import AnyColourCore
import SwiftUI

/// The handwriting gym: practise phrases, write freely, then mark what the app read.
struct GymView: View {
    @State private var session: GymSession
    @State private var rounds = 10
    @State private var forgetting = false
    @Environment(\.dismiss) private var dismiss

    init(coach: WritingCoach) { _session = State(initialValue: GymSession(coach: coach)) }

    private var coach: WritingCoach { session.coach }

    var body: some View {
        NavigationStack {
            content
                .padding()
                .frame(maxWidth: 820, maxHeight: .infinity)
                .frame(maxWidth: .infinity)
                .navigationTitle("Handwriting Gym")
                #if os(iOS)
                    .navigationBarTitleDisplayMode(.inline)
                #endif
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Close") {
                            // Words practised so far count, even in a round left early.
                            Task { await coach.finish() }
                            dismiss()
                        }
                        .accessibilityIdentifier("gymClose")
                    }
                }
        }
        #if os(iOS)
            .presentationSizing(.page)
        #else
            .frame(width: 760, height: 620)
        #endif
        // A stroke that starts near the top must not pull the page away.
        .interactiveDismissDisabled(session.step != .start && session.step != .finished)
        .task { await coach.load() }
        .confirmationDialog("Delete all handwriting samples?", isPresented: $forgetting, titleVisibility: .visible) {
            Button("Delete Samples", role: .destructive) { Task { await coach.forgetEverything() } }
        } message: {
            Text("Handwriting will be read as it was before any practice.")
        }
    }

    @ViewBuilder private var content: some View {
        switch session.step {
        case .start: start
        case .copying(let index): copying(index)
        case .writing: writing
        case .marking: GymMarking(session: session)
        case .finished: finished
        }
    }

    private var start: some View {
        ScrollView {
            VStack(spacing: 24) {
                Image(systemName: "pencil.and.scribble").font(.largeTitle).foregroundStyle(.tint)
                    .accessibilityHidden(true)
                Text("Teach the app to read your handwriting").font(.title2.bold())
                Text("Copy some phrases, write something of your own, then point out the words it got wrong.")
                    .foregroundStyle(.secondary)
                Picker("Phrases", selection: $rounds) {
                    ForEach([5, 10, 20], id: \.self) { Text("\($0) phrases").tag($0) }
                }
                .pickerStyle(.segmented)
                .frame(maxWidth: 360)
                Button("Start Practice") { session.begin(rounds: rounds) }
                    .buttonStyle(.borderedProminent).controlSize(.large)
                    .accessibilityIdentifier("gymStart")
                Button("Skip to Free Writing") { session.writeFreely() }
                    .accessibilityIdentifier("gymFree")
                GymProgress(coach: coach)
                if !coach.profile.samples.isEmpty || coach.problem != nil {
                    Button("Delete Handwriting Samples…", role: .destructive) { forgetting = true }
                }
                Text("Your samples stay on this device.").font(.footnote).foregroundStyle(.secondary)
            }
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
        }
    }

    private func copying(_ index: Int) -> some View {
        VStack(spacing: 20) {
            ProgressView(value: Double(index), total: Double(session.phrases.count)) {
                Text("Phrase \(index + 1) of \(session.phrases.count)").font(.subheadline)
            }
            Text("Write this").foregroundStyle(.secondary)
            Text(session.phrases[index]).font(.largeTitle).multilineTextAlignment(.center)
                .accessibilityIdentifier("gymPhrase")
            WritingPad(strokes: $session.strokes).frame(minHeight: 160, maxHeight: 280)
            note
            Spacer(minLength: 0)
            actions("Next", "gymNext") {
                await session.keepCopy()
            } extra: {
                Button("Skip") { Task { await session.skip() } }.accessibilityIdentifier("gymSkip")
            }
        }
    }

    private var writing: some View {
        VStack(spacing: 20) {
            Text("Now write anything you like").font(.title2.bold())
            WritingPad(strokes: $session.strokes, rules: 3)
            note
            actions("Read It", "gymRead") {
                await session.mark()
            } extra: {
                EmptyView()
            }
        }
    }

    private var finished: some View {
        ScrollView {
            VStack(spacing: 24) {
                if let score = session.score, score.words > 0 {
                    Text("Read \(score.right) of \(score.words) words right").font(.title.bold())
                        .accessibilityIdentifier("gymScore")
                }
                GymProgress(coach: coach)
                Button("Practise Again") { session.begin(rounds: rounds) }
                    .buttonStyle(.borderedProminent).controlSize(.large)
                Button("Write Something Else") { session.writeFreely() }
            }
            .frame(maxWidth: .infinity)
        }
    }

    /// Always takes up its line, so that the page does not jump under the pen.
    private var note: some View {
        Text(session.note ?? " ").font(.callout).foregroundStyle(.secondary).accessibilityIdentifier("gymNote")
    }

    private func actions(
        _ title: String, _ identifier: String, _ action: @escaping () async -> Void,
        @ViewBuilder extra: () -> some View
    ) -> some View {
        HStack(spacing: 16) {
            Button("Clear") { session.strokes = [] }.disabled(session.strokes.isEmpty)
                .accessibilityIdentifier("gymClear")
            extra()
            Spacer()
            if session.busy { ProgressView().controlSize(.small) }
            Button(title) { Task { await action() } }
                .buttonStyle(.borderedProminent)
                .disabled(session.strokes.isEmpty || session.busy)
                .accessibilityIdentifier(identifier)
        }
        .controlSize(.large)
    }
}

/// How well the app reads this hand so far.
struct GymProgress: View {
    let coach: WritingCoach

    var body: some View {
        VStack(spacing: 8) {
            if let problem = coach.problem {
                Label(problem, systemImage: "exclamationmark.triangle").foregroundStyle(.red)
            }
            if !coach.profile.samples.isEmpty {
                Text("\(coach.profile.samples.count) words learned").font(.headline)
                if coach.reader.helps {
                    let (plain, personal) = (percent(coach.reader.plainShare), percent(coach.reader.personalShare))
                    Text("Practice words read right: \(plain) without your samples, \(personal) with them.")
                } else {
                    Text("Your samples do not beat the standard reading yet, so it is left alone.")
                }
                let weak = coach.profile.weakLetters.prefix(5).map(String.init)
                if !weak.isEmpty { Text("Often misread: \(weak.joined(separator: ", "))") }
                let scores = coach.profile.scores.suffix(5)
                if scores.count > 1 {
                    Text("Recent free writing: \(scores.map { percent($0.share) }.joined(separator: " → "))")
                }
            }
        }
        .font(.callout)
        .foregroundStyle(.secondary)
        .multilineTextAlignment(.center)
    }

    private func percent(_ share: Double) -> String { share.formatted(.percent.precision(.fractionLength(0))) }
}
