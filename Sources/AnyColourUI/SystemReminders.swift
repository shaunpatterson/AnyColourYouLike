import AnyColourCore
import Foundation
import UserNotifications

#if canImport(UIKit)
    import UIKit
#else
    import AppKit
#endif

/// Notifications of this device.
@MainActor
final class SystemReminders: NSObject, ReminderCenter {
    nonisolated private static let prefix = "toDo"
    private static let options: UNAuthorizationOptions = [.alert, .sound]

    var onOpen: ((ToDo.ID) -> Void)?
    /// The system ends any program that asks for this without being an installed app, as tests and `swift run` are.
    private let center: UNUserNotificationCenter?

    override init() {
        center = Bundle.main.bundleURL.pathExtension == "app" ? .current() : nil
        super.init()
        center?.delegate = self
    }

    func mayNotify(asking: Bool) async -> Bool {
        guard let center else { return false }
        if asking { return (try? await center.requestAuthorization(options: Self.options)) ?? false }
        let status = await center.notificationSettings().authorizationStatus
        return status == .authorized || status == .provisional
    }

    func replace(with reminders: [Reminder], leaving open: Set<ToDo.ID>) async {
        guard let center else { return }
        center.removeAllPendingNotificationRequests()
        let kept = Set(open.map(Self.name))
        let shown = await center.deliveredNotifications().map(\.request.identifier)
        center.removeDeliveredNotifications(withIdentifiers: shown.filter { !kept.contains($0) })
        for reminder in reminders {
            let content = UNMutableNotificationContent()
            (content.title, content.body, content.sound) = (reminder.words, reminder.boardTitle, .default)
            content.threadIdentifier = reminder.toDo.board.uuidString
            let trigger = UNCalendarNotificationTrigger(dateMatching: reminder.time, repeats: false)
            // One the system will not take is no reason to go without the rest.
            try? await center.add(
                UNNotificationRequest(identifier: Self.name(reminder.toDo), content: content, trigger: trigger))
        }
    }

    nonisolated private static func name(_ id: ToDo.ID) -> String {
        [prefix, id.board.uuidString, id.box.item.uuidString, String(id.box.line)].joined(separator: "/")
    }

    nonisolated private static func id(_ name: String) -> ToDo.ID? {
        let parts = name.split(separator: "/").map(String.init)
        guard parts.count == 4, parts[0] == prefix, let board = UUID(uuidString: parts[1]),
            let item = UUID(uuidString: parts[2]), let line = Int(parts[3])
        else { return nil }
        return ToDo.ID(board: board, box: CheckBox(item: item, line: line))
    }

    /// Where the person can allow notifications after having refused them.
    static func openSettings() {
        #if canImport(UIKit)
            let page = UIApplication.openNotificationSettingsURLString
        #else
            let page = "x-apple.systempreferences:com.apple.Notifications-Settings.extension"
        #endif
        guard let url = URL(string: page) else { return }
        #if canImport(UIKit)
            UIApplication.shared.open(url)
        #else
            NSWorkspace.shared.open(url)
        #endif
    }
}

extension SystemReminders: UNUserNotificationCenterDelegate {
    /// Shown while the app is in use too.
    nonisolated func userNotificationCenter(
        _: UNUserNotificationCenter, willPresent _: UNNotification,
        // The protocol says it may escape.
        // swiftlint:disable:next unneeded_escaping
        withCompletionHandler done: @escaping (UNNotificationPresentationOptions) -> Void
    ) { done([.banner, .list, .sound]) }

    nonisolated func userNotificationCenter(
        _: UNUserNotificationCenter, didReceive response: UNNotificationResponse
    ) async {
        guard response.actionIdentifier == UNNotificationDefaultActionIdentifier,
            let id = Self.id(response.notification.request.identifier)
        else { return }
        await MainActor.run { onOpen?(id) }
    }
}
