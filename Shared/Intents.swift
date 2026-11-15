import AppIntents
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
