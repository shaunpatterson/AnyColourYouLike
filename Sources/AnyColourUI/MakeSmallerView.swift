import AnyColourCore
import SwiftUI

/// Chooses what may go to make a board smaller, with what each choice saves and what it costs.
struct MakeSmallerView: View {
    @Bindable var storage: StorageSession
    let board: UUID

    var body: some View {
        Form {
            if storage.work.isRunning, let title = storage.work.title {
                LongTaskProgress(task: storage.work, title: title)
            } else if let problem = storage.problem {
                Warning(text: problem)
            } else if let result = storage.result {
                Text(result).accessibilityIdentifier("smallerResult")
            } else if let plan = Binding($storage.plan), plan.wrappedValue.board == board {
                if plan.wrappedValue.isHopeless {
                    Text("Nothing here can be made smaller. Everything is as small as it needs to be.")
                } else {
                    SmallerChoices(plan: plan)
                    saving(plan.wrappedValue.saving)
                }
            }
        }
        .formStyle(.grouped)
        .navigationTitle("Make Smaller")
        .toolbar {
            if storage.result != nil || storage.problem != nil {
                DoneButton(storage: storage)
            } else {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Make Smaller") { Task { await storage.makeSmaller() } }
                        .disabled(storage.work.isRunning || (storage.plan?.saving ?? 0) <= 0)
                        .accessibilityIdentifier("makeSmallerNow")
                }
            }
        }
        .task { await storage.prepare(board) }
    }

    private func saving(_ bytes: Int) -> some View {
        Section {
            LabeledContent("Frees at Least", value: StorageSession.words(bytes))
                .fontWeight(.semibold)
                .accessibilityIdentifier("smallerSaving")
        } footer: {
            Text(warning)
        }
    }

    private var warning: String {
        var lines = ["The large files are deleted. This cannot be undone, so back up first if you may want them again."]
        if storage.model?.isOpen(board) == true {
            lines.append("The board closes for a moment, and there is nothing to undo when it opens again.")
        }
        if storage.model?.syncing.folderName != nil, storage.info(board)?.locked != true {
            lines.append("Devices you sync with get the smaller files too.")
        }
        return lines.joined(separator: " ")
    }
}

struct SmallerChoices: View {
    @Binding var plan: SmallerPlan

    var body: some View {
        Section {
            choice(
                "Shrink Pictures", \.shrinksPictures, isUseful: !plan.pictures.isEmpty,
                """
                They keep twice the detail they need at 100%. Zoomed in further, or made larger later, they look \
                softer.
                """, "smallerPictures")
            choice(
                "Shrink Videos to 1080p", \.shrinksVideos, isUseful: !plan.videos.isEmpty,
                "They look softer on a large screen. Their sound and length stay the same.", "smallerVideos")
            choice(
                "Remove Old Versions", \.removesOld, isUseful: !plan.oldVersions.isEmpty,
                plan.oldVersions.isEmpty
                    ? "There are none older than \(StorageSession.daysKept) days."
                    : "Older than \(StorageSession.daysKept) days: \(Self.list(plan.oldVersions)).", "smallerVersions")
            if plan.canRemoveNew {
                choice(
                    "Remove Newer Versions Too", \.removesNew, isUseful: true,
                    "All of the version history: \(Self.list(plan.allVersions)).", "smallerNewVersions")
            }
        } footer: {
            if plan.holders > 0 {
                Label(Self.words(forHolders: plan.holders), systemImage: "exclamationmark.triangle")
                    .accessibilityIdentifier("smallerHeld")
            }
        }
    }

    private func choice(
        _ title: String, _ value: WritableKeyPath<SmallerPlan, Bool>, isUseful: Bool, _ cost: String, _ name: String
    ) -> some View {
        Toggle(isOn: Binding(get: { isUseful && plan[keyPath: value] }, set: { plan[keyPath: value] = $0 })) {
            LabeledContent(title) {
                Text(isUseful ? StorageSession.words(plan.saving(by: value)) : "Nothing to Save")
            }
            Text(cost)
        }
        .disabled(!isUseful)
        .accessibilityIdentifier(name)
    }

    /// How many versions there are, and those people gave a name.
    static func list(_ versions: [String?]) -> String {
        let count = versions.count == 1 ? "1 version" : "\(versions.count) versions"
        let names = versions.compactMap(\.self).map { "“\($0)”" }
        return names.isEmpty ? count : "\(count), among them \(names.formatted(.list(type: .and)))"
    }

    static func words(forHolders count: Int) -> String {
        count == 1
            ? "An earlier version still uses large files, so those stay as they are until it goes too."
            : "\(count) earlier versions still use large files, so those stay as they are until they go too."
    }
}
