import AnyColourCore
import Foundation
import Observation

/// What shows notifications. Replaced in tests.
@MainActor
protocol ReminderCenter: AnyObject {
    /// Whether notifications may be shown. Only if `asking` is the person asked, and only if they never were.
    func mayNotify(asking: Bool) async -> Bool
    /// Sets these reminders and no others. What has already been shown is taken away, but for lines still to be done.
    func replace(with reminders: [Reminder], leaving open: Set<ToDo.ID>) async
    /// Called when somebody taps a notification.
    var onOpen: ((ToDo.ID) -> Void)? { get set }
}

/// Reminders of what is due. Off until somebody turns them on.
@MainActor
@Observable
final class ReminderSession {
    private struct Settings: Codable { var isOn = false }

    private(set) var isOn: Bool
    /// The person wants reminders, and the system's settings do not allow them.
    private(set) var isRefused = false
    @ObservationIgnored var center: any ReminderCenter { didSet { listen() } }
    /// Called when somebody taps a notification.
    @ObservationIgnored var onOpen: ((ToDo.ID) -> Void)?
    @ObservationIgnored private let settings: URL
    @ObservationIgnored private var planned: (reminders: [Reminder], open: Set<ToDo.ID>)?
    @ObservationIgnored private var working: Task<Void, Never>?

    init(settings: URL, center: any ReminderCenter) {
        (self.settings, self.center) = (settings, center)
        let saved = try? JSONDecoder().decode(Settings.self, from: Data(contentsOf: settings))
        isOn = saved?.isOn ?? false
        listen()
    }

    private func listen() { center.onOpen = { [weak self] in self?.onOpen?($0) } }

    /// Asks for permission the first time. Returns whether they are on now.
    func turn(on: Bool) async -> Bool {
        isRefused = false
        if on {
            guard await center.mayNotify(asking: true) else {
                isRefused = true
                return false
            }
        }
        isOn = on
        try? JSONEncoder().encode(Settings(isOn: on)).write(to: settings, options: .atomic)
        planned = nil
        if !on { await set([], open: []) }
        return on
    }

    /// Makes the reminders fit what is still to be done.
    func follow(_ toDos: [ToDo], clock: WallClock) async {
        guard isOn else { return }
        isRefused = await !center.mayNotify(asking: false)
        let reminders = Reminder.plan(toDos, now: clock.now(), calendar: clock.calendar())
        // It may have been turned off while the system answered.
        if isOn { await set(reminders, open: Set(toDos.lazy.filter { $0.due != nil }.map(\.id))) }
    }

    private func set(_ reminders: [Reminder], open: Set<ToDo.ID>) async {
        if let planned, planned.reminders == reminders, planned.open == open { return }
        planned = (reminders, open)
        // One after the other, or the last to start might not be the last to finish.
        let work = Task { [working, center] in
            await working?.value
            await center.replace(with: reminders, leaving: open)
        }
        working = work
        await work.value
    }
}
