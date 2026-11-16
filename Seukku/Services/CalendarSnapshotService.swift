import EventKit
import Foundation
import SeukkuKit

/// Reads today's next event and open reminders (EventKit) into the app model,
/// which then publishes them to the widget snapshot in the App Group.
@MainActor
enum CalendarSnapshotService {
    private static let store = EKEventStore()

    struct Status {
        var connected: Bool
        var title: String
        var detail: String
    }

    static var statusText: Status {
        let events = EKEventStore.authorizationStatus(for: .event) == .fullAccess
        let reminders = EKEventStore.authorizationStatus(for: .reminder) == .fullAccess
        if events || reminders {
            return Status(connected: true, title: "Connected",
                          detail: [events ? "Calendar" : nil, reminders ? "Reminders" : nil].compactMap { $0 }.joined(separator: " · "))
        }
        return Status(connected: false, title: "Not connected", detail: "Show your next event and to-dos on the Lock Screen")
    }

    static func requestAccessAndRefresh(model: AppModel) async {
        _ = try? await store.requestFullAccessToEvents()
        _ = try? await store.requestFullAccessToReminders()
        await refresh(model: model)
    }

    static func refresh(model: AppModel) async {
        let now = Date.now
        if EKEventStore.authorizationStatus(for: .event) == .fullAccess {
            let end = Calendar.current.date(byAdding: .day, value: 1, to: Calendar.current.startOfDay(for: now))!
            let predicate = store.predicateForEvents(withStart: now, end: end, calendars: nil)
            let next = store.events(matching: predicate).filter { !$0.isAllDay }.sorted { $0.startDate < $1.startDate }.first
            model.nextEvent = next.map { EventSnapshot(title: $0.title ?? "Event", start: $0.startDate, detail: $0.location ?? $0.calendar.title) }
        }
        if EKEventStore.authorizationStatus(for: .reminder) == .fullAccess {
            // To-dos checked on the Lock Screen widget become completed Reminders.
            for todo in model.todos where todo.isDone {
                if let reminder = store.calendarItem(withIdentifier: todo.id) as? EKReminder, !reminder.isCompleted {
                    reminder.isCompleted = true
                    try? store.save(reminder, commit: false)
                }
            }
            try? store.commit()
            let predicate = store.predicateForIncompleteReminders(withDueDateStarting: nil, ending: Calendar.current.date(byAdding: .day, value: 1, to: now), calendars: nil)
            let todos: [TodoSnapshot] = await withCheckedContinuation { cont in
                store.fetchReminders(matching: predicate) { reminders in
                    let mapped = (reminders ?? []).prefix(3).map {
                        TodoSnapshot(id: $0.calendarItemIdentifier, title: $0.title ?? "To-do", isDone: $0.isCompleted)
                    }
                    cont.resume(returning: Array(mapped))
                }
            }
            model.todos = todos
        }
        model.publishToWidgets()
    }
}
