import AppIntents
import UserNotifications
import os
import SeukkuKit
import WidgetKit
#if canImport(ActivityKit)
import ActivityKit
#endif

/// Tap-to-check from the Lock Screen to-do widget (interactive widget, iOS 17+).
struct ToggleTodoIntent: AppIntent {
    static let title: LocalizedStringResource = "Toggle To-do"
    static let isDiscoverable = false

    @Parameter(title: "To-do ID") var todoID: String

    init() {}
    init(todoID: String) { self.todoID = todoID }

    func perform() async throws -> some IntentResult {
        try SharedStore.shared.toggleTodo(id: todoID)
        WidgetCenter.shared.reloadAllTimelines()
        return .result()
    }
}

/// Starts (or restarts) the countdown Live Activity from a widget button — no push server needed.
/// Live Activities expire after ~8 h on the Lock Screen, so the widget offers this as a one-tap restart.
struct StartCountdownActivityIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Show Countdown Banner"
    static let description = IntentDescription("Shows your Seukku countdown as a Live Activity on the Lock Screen.")

    init() {}

    func perform() async throws -> some IntentResult {
        #if canImport(ActivityKit)
        guard let countdown = SharedStore.shared.loadSnapshot().countdown else { return .result() }
        await CountdownActivityController.start(countdown: countdown)
        #endif
        return .result()
    }
}

#if canImport(ActivityKit)
enum CountdownActivityController {
    static func start(countdown: Countdown, sticker: StarterSticker = .mug) async {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        for activity in Activity<CountdownActivityAttributes>.activities {
            await activity.end(nil, dismissalPolicy: .immediate)
        }
        let state = CountdownActivityAttributes.ContentState(targetDate: countdown.targetDate, startDate: countdown.startDate, sticker: sticker)
        _ = try? Activity.request(
            attributes: CountdownActivityAttributes(title: countdown.title),
            content: .init(state: state, staleDate: countdown.targetDate)
        )
    }
}
#endif

// MARK: - Focus timer

/// Starts a focus block from the Lock Screen widget without opening the app (default 25 min).
struct StartFocusIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Start Focus"
    static let description = IntentDescription("Starts a Seukku focus timer on your Lock Screen.")

    @Parameter(title: "Minutes", default: 25, inclusiveRange: (1, 60)) var minutes: Int

    init() {}
    init(minutes: Int) { self.minutes = minutes }

    func perform() async throws -> some IntentResult {
        await FocusController.start(minutes: minutes, style: .preferred, reward: .preferred)
        WidgetCenter.shared.reloadAllTimelines()
        return .result()
    }
}

/// Ends the running focus block early (from the Live Activity or the widget).
struct EndFocusIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "End Focus Early"
    static let isDiscoverable = false

    init() {}

    func perform() async throws -> some IntentResult {
        await FocusController.endEarly()
        WidgetCenter.shared.reloadAllTimelines()
        return .result()
    }
}

/// One place that starts and stops a focus block, so the app, widget button and Live Activity stay in step.
/// The session lives in the App Group (`SharedStore.focusURL`).
private let focusLog = Logger(subsystem: "app.seukku", category: "focus")

enum FocusController {
    static let doneNotificationID = "focus-done"

    @discardableResult
    static func start(minutes: Int, style: FocusStyle = .disc, reward: FocusReward? = nil,
                      planned: FocusSession.PlannedRef? = nil, now: Date = .now) async -> FocusSession {
        let session = FocusSession(startDate: now, minutes: minutes, style: style, reward: reward, planned: planned)
        try? SharedStore.shared.saveFocus(session)
        await scheduleDoneNotification(for: session)
        #if canImport(ActivityKit)
        await endAllActivities()
        if ActivityAuthorizationInfo().areActivitiesEnabled {
            let state = FocusActivityAttributes.ContentState(startDate: session.startDate, endDate: session.endDate)
            do {
                _ = try Activity.request(
                    attributes: FocusActivityAttributes(sessionID: session.id, minutes: session.minutes),
                    content: .init(state: state, staleDate: session.endDate)
                )
            } catch {
                focusLog.error("Focus Live Activity failed: \(error.localizedDescription, privacy: .public)")
            }
        } else {
            focusLog.notice("Live Activities are turned off for Seukku")
        }
        #endif
        return session
    }

    /// The knob was turned while running: move the end time, then update the alert and the Live Activity.
    static func setRemaining(minutes: Int, now: Date = .now) async -> FocusSession? {
        guard var session = SharedStore.shared.loadFocus(), session.isRunning(at: now) else { return nil }
        session.setRemaining(minutes: minutes, now: now)
        try? SharedStore.shared.saveFocus(session)
        await scheduleDoneNotification(for: session)
        #if canImport(ActivityKit)
        let state = FocusActivityAttributes.ContentState(startDate: session.startDate, endDate: session.endDate)
        for activity in Activity<FocusActivityAttributes>.activities where activity.attributes.sessionID == session.id {
            await activity.update(.init(state: state, staleDate: session.endDate))
        }
        #endif
        return session
    }

    static func endEarly(now: Date = .now) async {
        guard var session = SharedStore.shared.loadFocus(), session.isRunning(at: now) else { return }
        session.endedEarlyAt = now
        try? SharedStore.shared.saveFocus(session)
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [doneNotificationID])
        #if canImport(ActivityKit)
        await endAllActivities()
        #endif
    }

    /// Clears the Live Activity once a block is over (it can't remove itself when the timer hits 0).
    static func finishIfDue(now: Date = .now) async {
        #if canImport(ActivityKit)
        guard let session = SharedStore.shared.loadFocus(), !session.isRunning(at: now) else { return }
        for activity in Activity<FocusActivityAttributes>.activities where activity.attributes.sessionID == session.id {
            await activity.end(nil, dismissalPolicy: .default)
        }
        #endif
    }

    #if canImport(ActivityKit)
    private static func endAllActivities() async {
        for activity in Activity<FocusActivityAttributes>.activities {
            await activity.end(nil, dismissalPolicy: .immediate)
        }
    }
    #endif

    /// A quiet "done" alert at the end, in case the phone is face down. No guilt copy (rulebook N0).
    private static func scheduleDoneNotification(for session: FocusSession) async {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [doneNotificationID])
        let content = UNMutableNotificationContent()
        content.title = "Focus done"
        content.body = "\(session.minutes) minutes. A focus stamp is waiting in your Sticker Book."
        content.sound = .default
        content.userInfo = ["url": "seukku://focus"]
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: max(1, session.endDate.timeIntervalSinceNow), repeats: false)
        try? await center.add(UNNotificationRequest(identifier: doneNotificationID, content: content, trigger: trigger))
    }
}
