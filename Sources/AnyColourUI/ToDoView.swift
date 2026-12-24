import AnyColourCanvas
import AnyColourCore
import Combine
import SwiftUI

/// Opens the To Do list from a menu.
struct ToDoItem: MenuContent {
    let model: AppModel

    var entries: [MenuEntry] {
        MenuCommand("To Do", systemImage: "checklist") { model.showToDos() }.accessibilityIdentifier("showToDos")
    }
}

/// The To Do list with all the room there is, while no board is open.
struct ToDoPage: View {
    let model: AppModel

    var body: some View {
        List { ToDoSections(model: model) }
            .navigationTitle("To Do")
    }
}

/// Every unticked checklist line, by when it is due. Part of a list: the library's, beside an open board.
struct ToDoSections: View {
    let model: AppModel

    private var toDos: ToDoSession { model.toDos }

    var body: some View {
        Section { ReminderSwitch(model: model) }
        let parts = toDos.parts
        if toDos.list == nil {
            ProgressView("Looking through your boards…").frame(maxWidth: .infinity)
        } else if parts.isEmpty {
            ContentUnavailableView(
                "Nothing to Do", systemImage: "checklist",
                description: Text("Checklist lines without a tick show up here, from all your boards."))
        }
        ForEach(parts) { part in
            Section(Self.title(part.id)) {
                ForEach(part.toDos) { ToDoRow(model: model, toDo: $0, part: part.id) }
            }
        }
        if let list = toDos.list, list.lockedBoards + list.unreadableBoards > 0 { leftOut(list) }
    }

    private static func title(_ part: ToDo.Part) -> String {
        switch part {
        case .overdue: "Overdue"
        case .today: "Today"
        case .later: "Later"
        case .undated: "No Date"
        }
    }

    private func leftOut(_ list: ToDoList) -> some View {
        Section {
            if list.lockedBoards > 0 {
                Label(
                    list.lockedBoards == 1
                        ? "1 locked board is left out." : "\(list.lockedBoards) locked boards are left out.",
                    systemImage: "lock"
                )
                .accessibilityIdentifier("toDoLocked")
            }
            if list.unreadableBoards > 0 {
                Label(
                    list.unreadableBoards == 1
                        ? "1 board could not be read." : "\(list.unreadableBoards) boards could not be read.",
                    systemImage: "exclamationmark.triangle")
            }
        }
        .font(.callout)
        .foregroundStyle(.secondary)
    }
}

private struct ToDoRow: View {
    let model: AppModel
    let toDo: ToDo
    let part: ToDo.Part

    /// The day where the heading does not say it, the time, and the board.
    private var details: String {
        let due = part == .today ? toDo.due?.timeWords(locale: .current) : toDo.due?.words
        return [due, toDo.boardTitle].compactMap(\.self).joined(separator: " · ")
    }

    var body: some View {
        let isTicked = model.toDos.isTicked(toDo)
        HStack(spacing: HitTarget.spacing) {
            Button {
                Task { await model.toDos.toggle(toDo) }
            } label: {
                Image(systemName: isTicked ? "checkmark.square.fill" : "square").imageScale(.large).hitTarget()
            }
            .disabled(!toDo.isEditable)
            .accessibilityLabel("\(isTicked ? "Uncheck" : "Check") \(toDo.words)")
            .accessibilityHint(toDo.isEditable ? "" : "Locked on its board")
            .accessibilityIdentifier("tick-\(toDo.words)")
            Button {
                Task { await model.open(toDo.id) }
            } label: {
                VStack(alignment: .leading) {
                    Text(toDo.words).strikethrough(isTicked).lineLimit(3)
                    Text(details).font(.caption).foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, minHeight: HitTarget.side, alignment: .leading)
                .contentShape(.rect)
            }
            .accessibilityHint("Opens the board")
            .accessibilityIdentifier("toDo-\(toDo.words)")
        }
        .buttonStyle(.plain)
    }
}

/// The one switch for reminders.
private struct ReminderSwitch: View {
    let model: AppModel

    private var reminders: ReminderSession { model.toDos.reminders }

    var body: some View {
        VStack(alignment: .leading) {
            Toggle(
                "Reminders",
                isOn: Binding(get: { reminders.isOn }, set: { on in Task { await model.turnReminders(on: on) } })
            )
            .toggleStyle(.switch)
            .accessibilityIdentifier("toDoReminders")
            Text("A notification when a line is due, or at \(morning) if it has no time.")
                .font(.caption)
                .foregroundStyle(.secondary)
            if reminders.isRefused {
                Label("Notifications are not allowed for this app.", systemImage: "bell.slash").font(.caption)
                Button("Open Settings") { SystemReminders.openSettings() }
                    .accessibilityIdentifier("reminderSettings")
            }
        }
    }

    private var morning: String {
        DueDate(year: 2_000, month: 1, day: 1, minute: Reminder.morning)?.timeWords(locale: .current) ?? ""
    }
}

/// Keeps To Do right when the day, the clock or the time zone changes while the app is open.
struct ToDoClockwork: ViewModifier {
    let model: AppModel

    private static let changes = Publishers.MergeMany(
        [Notification.Name.NSCalendarDayChanged, .NSSystemClockDidChange, .NSSystemTimeZoneDidChange]
            .map { NotificationCenter.default.publisher(for: $0) }
    )
    .receive(on: RunLoop.main)

    func body(content: Content) -> some View { content.onReceive(Self.changes) { _ in model.toDos.follow() } }
}
