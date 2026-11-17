import Foundation
import SeukkuKit
import UIKit
import UserNotifications

/// Schedules the Daily Snap as local notifications at random times (rolling 14-day batch).
/// `refill` runs on every launch: it only adds days that have no pending or delivered snap yet,
/// so relaunching never produces a second snap on the same day.
enum SnapNotificationScheduler {
    static let categoryID = "DAILY_SNAP"
    static let snapNowAction = "SNAP_NOW"
    static let snapURL = URL(string: "seukku://snap")!
    private static let idPrefix = "daily-snap-"

    static func requestAuthorization() async -> Bool {
        (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])) ?? false
    }

    static func registerCategory() {
        let snap = UNNotificationAction(identifier: snapNowAction, title: "Snap now", options: [.foreground])
        let category = UNNotificationCategory(identifier: categoryID, actions: [snap], intentIdentifiers: [])
        UNUserNotificationCenter.current().setNotificationCategories([category])
    }

    /// - Parameter replaceExisting: pass `true` after the user changes the snap window, so future days get new times.
    ///   Days that already had a snap delivered are still skipped.
    static func refill(settings: SnapSettings, days: Int = 14, replaceExisting: Bool = false) async {
        let center = UNUserNotificationCenter.current()
        var pending = await center.pendingNotificationRequests().filter { $0.identifier.hasPrefix(idPrefix) }
        if replaceExisting || !settings.isEnabled {
            center.removePendingNotificationRequests(withIdentifiers: pending.map(\.identifier))
            pending = []
        }
        let delivered = await center.deliveredNotifications().filter { $0.request.identifier.hasPrefix(idPrefix) }
        let covered = Set(pending.compactMap { ($0.trigger as? UNCalendarNotificationTrigger)?.nextTriggerDate() }
                          + delivered.map(\.date))

        let times = SnapScheduler.randomTimes(settings: settings, days: days, excludingDays: covered,
                                              limit: SnapScheduler.maxPending - pending.count)
        for date in times {
            let content = UNMutableNotificationContent()
            content.title = "Daily Snap ✿"
            content.body = "Today's prompt: \(SnapScheduler.prompt(for: date)). You have 5 min to snap!"
            content.categoryIdentifier = categoryID
            content.interruptionLevel = .timeSensitive
            let comps = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute, .second], from: date)
            let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
            let id = idPrefix + date.formatted(.iso8601)
            try? await center.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
        }
    }
}

/// Routes notification taps and the "Snap now" action to Quick Camera.
final class NotificationDelegate: NSObject, UNUserNotificationCenterDelegate {
    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
        // "Focus done" opens the focus screen, which hands out the stamp.
        if let link = response.notification.request.content.userInfo["url"] as? String, let url = URL(string: link) {
            await MainActor.run { UIApplication.shared.open(url) }
            return
        }
        guard response.notification.request.content.categoryIdentifier == SnapNotificationScheduler.categoryID,
              response.actionIdentifier != UNNotificationDismissActionIdentifier else { return }
        await MainActor.run { UIApplication.shared.open(SnapNotificationScheduler.snapURL) }
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .sound]
    }
}

final class AppDelegate: NSObject, UIApplicationDelegate {
    let notificationDelegate = NotificationDelegate()

    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        UNUserNotificationCenter.current().delegate = notificationDelegate
        return true
    }

    /// Portrait everywhere except the running Segment focus face (`Orientation`).
    func application(_ application: UIApplication, supportedInterfaceOrientationsFor window: UIWindow?) -> UIInterfaceOrientationMask {
        MainActor.assumeIsolated { Orientation.allowed }
    }
}
