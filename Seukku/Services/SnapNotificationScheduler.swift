import Foundation
import SeukkuKit
import UserNotifications

/// Schedules the Daily Snap as local notifications at random times (rolling 14-day batch).
/// Call `refill` on every app launch so the queue never runs dry.
enum SnapNotificationScheduler {
    static let categoryID = "DAILY_SNAP"
    static let snapNowAction = "SNAP_NOW"
    private static let idPrefix = "daily-snap-"

    static func requestAuthorization() async -> Bool {
        (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])) ?? false
    }

    static func registerCategory() {
        let snap = UNNotificationAction(identifier: snapNowAction, title: "Snap now", options: [.foreground])
        let category = UNNotificationCategory(identifier: categoryID, actions: [snap], intentIdentifiers: [])
        UNUserNotificationCenter.current().setNotificationCategories([category])
    }

    static func refill(settings: SnapSettings, days: Int = 14) async {
        let center = UNUserNotificationCenter.current()
        let pending = await center.pendingNotificationRequests().map(\.identifier).filter { $0.hasPrefix(idPrefix) }
        center.removePendingNotificationRequests(withIdentifiers: pending)

        for date in SnapScheduler.randomTimes(settings: settings, days: days) {
            let content = UNMutableNotificationContent()
            content.title = "Daily Snap ✿"
            content.body = "Today's prompt: \(SnapScheduler.prompt(for: date)). You have 5 min to snap!"
            content.categoryIdentifier = categoryID
            content.interruptionLevel = .timeSensitive
            content.userInfo = ["url": "seukku://snap"]
            let comps = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute, .second], from: date)
            let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
            let id = idPrefix + ISO8601DateFormatter().string(from: date)
            try? await center.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
        }
    }
}
