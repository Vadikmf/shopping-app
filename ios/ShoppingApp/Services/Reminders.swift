import Foundation
import UserNotifications

/// Локальные напоминания «купить <позиция>» по времени.
enum Reminders {
    static func requestAccess() {
        UNUserNotificationCenter.current()
            .requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in }
    }

    static func schedule(name: String, at date: Date) {
        let content = UNMutableNotificationContent()
        content.title = NSLocalizedString("Купить", comment: "notifications")
        content.body = name
        let comps = Calendar.current.dateComponents(
            [.year, .month, .day, .hour, .minute], from: date)
        let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
        UNUserNotificationCenter.current().add(
            UNNotificationRequest(identifier: requestID(name),
                                  content: content, trigger: trigger))
    }

    static func cancel(name: String) {
        UNUserNotificationCenter.current()
            .removePendingNotificationRequests(withIdentifiers: [requestID(name)])
    }

    private static func requestID(_ name: String) -> String { "remind:\(name)" }
}
