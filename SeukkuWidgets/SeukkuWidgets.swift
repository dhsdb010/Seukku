import AppIntents
import SwiftUI
import WidgetKit
import SeukkuKit

@main
struct SeukkuWidgetBundle: WidgetBundle {
    var body: some Widget {
        CountdownWidget()
        NextEventWidget()
        TodoWidget()
        CountdownLiveActivity()
    }
}

// MARK: - Timeline

struct SnapshotEntry: TimelineEntry {
    let date: Date
    let snapshot: WidgetSnapshot
}

struct SnapshotProvider: TimelineProvider {
    func placeholder(in context: Context) -> SnapshotEntry { SnapshotEntry(date: .now, snapshot: .placeholder) }

    func getSnapshot(in context: Context, completion: @escaping (SnapshotEntry) -> Void) {
        completion(SnapshotEntry(date: .now, snapshot: SharedStore.shared.loadSnapshot()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<SnapshotEntry>) -> Void) {
        let snapshot = SharedStore.shared.loadSnapshot()
        // One entry per upcoming midnight keeps "D-14" correct without the app running.
        let cal = Calendar.current
        let start = cal.startOfDay(for: .now)
        let entries = [SnapshotEntry(date: .now, snapshot: snapshot)] + (1...7).compactMap { d in
            cal.date(byAdding: .day, value: d, to: start).map { SnapshotEntry(date: $0, snapshot: snapshot) }
        }
        completion(Timeline(entries: entries, policy: .atEnd))
    }
}

// MARK: - Countdown (circular + inline)

struct CountdownWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "SeukkuCountdown", provider: SnapshotProvider()) { entry in
            CountdownWidgetView(entry: entry)
                .containerBackground(.clear, for: .widget)
        }
        .configurationDisplayName("Countdown")
        .description("D-day ring for your Seukku countdown.")
        .supportedFamilies([.accessoryCircular, .accessoryInline])
    }
}

struct CountdownWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: SnapshotEntry

    var body: some View {
        if let c = entry.snapshot.countdown {
            switch family {
            case .accessoryInline:
                Text("\(c.title.components(separatedBy: " ·").first ?? c.title) · \(c.dLabel(from: entry.date))")
            default:
                // Tapping the ring restarts the Live Activity banner (they expire after ~8 h).
                Button(intent: StartCountdownActivityIntent()) {
                    Gauge(value: c.progress(at: entry.date)) {
                        Text(c.category.title.uppercased())
                    } currentValueLabel: {
                        Text(c.dLabel(from: entry.date)).font(.numeral(14)).minimumScaleFactor(0.6)
                    }
                    .gaugeStyle(.accessoryCircularCapacity)
                }
                .buttonStyle(.plain)
            }
        } else {
            Text("Set a countdown")
        }
    }
}

// MARK: - Next event (rectangular)

struct NextEventWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "SeukkuNextEvent", provider: SnapshotProvider()) { entry in
            VStack(alignment: .leading, spacing: 1) {
                Text(nextEventHeader(entry.snapshot.nextEvent)).font(.system(size: 11, weight: .semibold)).widgetAccentable()
                NextEventLines(event: entry.snapshot.nextEvent)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .containerBackground(.clear, for: .widget)
        }
        .configurationDisplayName("Next Event")
        .description("Your next calendar event today.")
        .supportedFamilies([.accessoryRectangular])
    }
}

// MARK: - To-dos (rectangular, interactive)

struct TodoWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "SeukkuTodo", provider: SnapshotProvider()) { entry in
            let todos = entry.snapshot.todos
            VStack(alignment: .leading, spacing: 1) {
                Text("TODAY · \(todos.filter { !$0.isDone }.count) left").font(.system(size: 11, weight: .semibold)).widgetAccentable()
                ForEach(todos.prefix(2)) { t in
                    Button(intent: ToggleTodoIntent(todoID: t.id)) {
                        HStack(spacing: 4) {
                            Image(systemName: t.isDone ? "checkmark.circle.fill" : "circle")
                            Text(t.title).strikethrough(t.isDone)
                        }
                        .font(.system(size: 14, weight: t.isDone ? .regular : .semibold))
                        .opacity(t.isDone ? 0.6 : 1)
                    }
                    .buttonStyle(.plain)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .containerBackground(.clear, for: .widget)
        }
        .configurationDisplayName("To-dos")
        .description("Tap to check off today's to-dos.")
        .supportedFamilies([.accessoryRectangular])
    }
}

// MARK: - Live Activity

struct CountdownLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: CountdownActivityAttributes.self) { context in
            CountdownBannerView(title: context.attributes.title,
                                targetDate: context.state.targetDate,
                                startDate: context.state.startDate,
                                sticker: context.state.sticker)
                .activityBackgroundTint(Theme.paper)
                .activitySystemActionForegroundColor(Theme.ink)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    StickerView(context.state.sticker, tint: StickerView.defaultTint(context.state.sticker)).frame(width: 44, height: 44)
                }
                DynamicIslandExpandedRegion(.center) {
                    Text(context.attributes.title).font(.system(size: 13, weight: .semibold)).lineLimit(1)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    Text(context.state.targetDate, style: .relative).font(.numeral(22))
                }
            } compactLeading: {
                StickerView(context.state.sticker, tint: StickerView.defaultTint(context.state.sticker)).frame(width: 20, height: 20)
            } compactTrailing: {
                Text(Countdown(title: "", targetDate: context.state.targetDate, category: .exam).dLabel()).font(.numeral(13))
            } minimal: {
                StickerView(context.state.sticker, tint: StickerView.defaultTint(context.state.sticker)).frame(width: 20, height: 20)
            }
        }
    }
}
