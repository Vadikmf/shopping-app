import Foundation
import UserNotifications
import CoreLocation

/// Локальные напоминания «купить <позиция>»: по времени и/или при входе
/// в геозону магазина.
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

    /// Напоминание при входе в радиус 300 м от магазина.
    static func scheduleGeo(name: String) {
        guard StoreLocation.enabled else { return }
        let content = UNMutableNotificationContent()
        content.title = NSLocalizedString("Купить", comment: "notifications")
        content.body = name + " — " + NSLocalizedString("вы рядом с магазином",
                                                        comment: "notifications")
        let region = CLCircularRegion(
            center: StoreLocation.coordinate, radius: 300,
            identifier: "geo:" + name)
        region.notifyOnEntry = true
        region.notifyOnExit = false
        let trigger = UNLocationNotificationTrigger(region: region, repeats: false)
        UNUserNotificationCenter.current().add(
            UNNotificationRequest(identifier: "georemind:" + name,
                                  content: content, trigger: trigger))
    }

    static func cancel(name: String) {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(
            withIdentifiers: [requestID(name), "georemind:" + name])
    }

    private static func requestID(_ name: String) -> String { "remind:\(name)" }
}
