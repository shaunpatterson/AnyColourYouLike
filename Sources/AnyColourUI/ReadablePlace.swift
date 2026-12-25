import AnyColourCore
import SwiftUI

extension CopyFormat {
    var title: String {
        switch self {
        case .pdf: "PDF"
        case .markdown: "Markdown Outline"
        case .webPage: "Web Page"
        }
    }
}

/// The folder with files of the boards that other apps can open.
struct ReadablePlace: View {
    static let place = "readable"

    let readable: ReadableSession
    let facts: CopyFacts
    let time: CopyClock
    @Binding var isChoosing: Bool

    var body: some View {
        Section {
            if readable.settings.folder != nil {
                Toggle("Keep Up to Date", isOn: isOn).accessibilityIdentifier("readableOn")
            }
            if let copy = facts.readable {
                Picker("Copy Boards As", selection: format) {
                    ForEach(CopyFormat.allCases, id: \.self) { Text($0.title) }
                }
                .accessibilityIdentifier("readableFormat")
                CopyRows(facts: facts, copy: copy, title: "Last Copied", age: time.age(of: copy.last))
                ForEach(readable.remarks, id: \.self) { Warning(text: $0) }
                if let left { Warning(text: left) }
                if readable.work.isRunning, let title = readable.work.title {
                    LongTaskProgress(task: readable.work, title: title)
                } else {
                    Button("Copy Now") { Task { await readable.copyNow() } }.accessibilityIdentifier("readableNow")
                }
            }
            if let problem = readable.problem { Warning(text: problem) }
            Button(readable.settings.folder == nil ? "Choose Folder…" : "Change Folder…") { isChoosing = true }
                .accessibilityIdentifier("readableFolder")
        } header: {
            Text("Readable Copies").id(Self.place)
        } footer: {
            Text(facts.readable == nil ? Self.offer : Self.rules)
        }
    }

    private var left: String? {
        switch readable.leftovers {
        case 0: nil
        case 1: "1 old copy could not be deleted yet, and can still be read there."
        default: "\(readable.leftovers) old copies could not be deleted yet, and can still be read there."
        }
    }

    private var isOn: Binding<Bool> {
        Binding(get: { readable.settings.isOn }, set: { next in Task { await readable.turn(on: next) } })
    }

    private var format: Binding<CopyFormat> {
        Binding(get: { readable.settings.format }, set: { next in Task { await readable.use(next) } })
    }

    private static let offer = """
        Off. Choose a folder, and a file of every board is kept up to date there, for Obsidian or any other app to \
        open. Locked boards are never copied. When you turn this off, the files stay where they are, but for that of a \
        board you lock.
        """

    private static let rules = """
        Each board is a file with its name, written when you close the board or leave the app. What covers hide is \
        left out, and so is a board with nothing on it. These files cannot be turned back into boards: that is what a \
        backup is for.

        Renaming a board renames its file. Deleting a board leaves the file until the board is gone from Recently \
        Deleted too. Locked boards are never copied, as anyone could read them there, and locking a board deletes its \
        file.

        A file that was changed by somebody else is never replaced or deleted. The next copy goes beside it. Give \
        each of your devices a folder of its own. When you choose another folder, the files in this one stay.
        """
}
