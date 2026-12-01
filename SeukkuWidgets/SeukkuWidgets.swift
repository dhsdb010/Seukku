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
        FocusWidget()
        FocusLiveActivity()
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
                                startDate: context.state.startDate)
                .activityBackgroundTint(.black)
                .activitySystemActionForegroundColor(.white)
        } dynamicIsland: { context in
            let c = Countdown(title: context.attributes.title, targetDate: context.state.targetDate,
                              startDate: context.state.startDate, category: .exam)
            let days = c.daysLeft()
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    BurstSticker(text: days > 0 ? "\(days)" : "D", size: 52).padding(.leading, 4).padding(.top, 4)
                }
                DynamicIslandExpandedRegion(.center) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(c.dLabel()).font(.focusNumber(40)).tracking(-0.4).lineLimit(1)
                        LALabel(text: (context.attributes.title.components(separatedBy: " · ").first ?? "")
                                + " · " + c.targetDate.formatted(.dateTime.month(.abbreviated).day()))
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(alignment: .leading, spacing: 8) {
                        Capsule().fill(LAPalette.track).frame(height: 4)
                            .overlay(alignment: .leading) {
                                GeometryReader { g in Capsule().fill(LAPalette.red).frame(width: g.size.width * c.progress()) }
                            }
                        if c.targetDate > .now {
                            Text(c.targetDate, style: .relative).font(.system(size: 12)).foregroundStyle(LAPalette.muted)
                        }
                    }
                    .padding(.horizontal, 14).padding(.bottom, 4)
                }
            } compactLeading: {
                BurstSticker(text: "", size: 20)
            } compactTrailing: {
                Text(c.dLabel()).font(.focusNumber(15)).monospacedDigit()
            } minimal: {
                Text(days > 0 ? "\(min(days, 99))" : "D").font(.focusNumber(13))
            }
        }
    }
}

// MARK: - Focus timer

struct FocusEntry: TimelineEntry {
    let date: Date
    let session: FocusSession?
}

struct FocusProvider: TimelineProvider {
    func placeholder(in context: Context) -> FocusEntry { FocusEntry(date: .now, session: nil) }

    func getSnapshot(in context: Context, completion: @escaping (FocusEntry) -> Void) {
        completion(FocusEntry(date: .now, session: SharedStore.shared.loadFocus()))
    }

    /// One entry now and one at the end, so the ring turns back into the start button by itself.
    func getTimeline(in context: Context, completion: @escaping (Timeline<FocusEntry>) -> Void) {
        let session = SharedStore.shared.loadFocus()
        var entries = [FocusEntry(date: .now, session: session)]
        if let session, session.isRunning() { entries.append(FocusEntry(date: session.endDate, session: session)) }
        completion(Timeline(entries: entries, policy: .never))
    }
}

/// Lock Screen circle: tap to start 25 minutes; while running it shows the time left.
struct FocusWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "SeukkuFocus", provider: FocusProvider()) { entry in
            FocusWidgetView(entry: entry).containerBackground(.clear, for: .widget)
        }
        .configurationDisplayName("Focus")
        .description("Start a 25-minute focus timer from your Lock Screen.")
        .supportedFamilies([.accessoryCircular])
    }
}

struct FocusWidgetView: View {
    let entry: FocusEntry

    var body: some View {
        if let s = entry.session, s.isRunning(at: entry.date) {
            ProgressView(timerInterval: s.startDate...s.endDate, countsDown: true) {
                Text("FOCUS")
            } currentValueLabel: {
                Text(timerInterval: s.startDate...s.endDate, countsDown: true)
                    .font(.focusNumber(12)).monospacedDigit().multilineTextAlignment(.center)
            }
            .progressViewStyle(.circular)
        } else {
            Button(intent: StartFocusIntent(minutes: 25)) {
                ZStack {
                    AccessoryWidgetBackground()
                    VStack(spacing: 0) {
                        Text("25").font(.focusNumber(20)).tracking(-0.2)
                        Text("FOCUS").font(.system(size: 8, weight: .semibold)).tracking(0.6)
                    }
                }
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Start a 25 minute focus")
        }
    }
}

struct FocusLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: FocusActivityAttributes.self) { context in
            FocusBannerView(attributes: context.attributes, state: context.state,
                            phase: FocusPhase(context.state, isStale: context.isStale))
                .activityBackgroundTint(.black)
                .activitySystemActionForegroundColor(.white)
        } dynamicIsland: { context in
            let state = context.state
            let phase = FocusPhase(state, isStale: context.isStale)
            let range = state.startDate...max(state.startDate, state.endDate)
            let minutes = Int((range.upperBound.timeIntervalSince(range.lowerBound) / 60).rounded())
            let reward = context.attributes.shownReward
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Group {
                        switch phase {
                        case .running: LARewardRing(reward: reward, range: range, size: 52)
                        case .stopped: LARewardRing(reward: reward, fraction: state.developed ?? 0, size: 52)
                        case .done: LARewardRing(reward: reward, fraction: 1, holo: true, size: 52)
                        }
                    }
                    .padding(.leading, 4).padding(.top, 4)
                }
                DynamicIslandExpandedRegion(.center) {
                    VStack(alignment: .leading, spacing: 2) {
                        if phase == .running {
                            Text(timerInterval: range, countsDown: true).font(.focusNumber(40)).tracking(-0.4).monospacedDigit()
                        } else {
                            Text(focusLength(range.upperBound.timeIntervalSince(range.lowerBound))).font(.focusNumber(40)).tracking(-0.4)
                        }
                        LALabel(text: phase == .running ? "Ends " + state.endDate.formatted(date: .omitted, time: .shortened)
                                : phase == .stopped ? "Stopped" : "Done")
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    LALabel(text: context.attributes.sideLabel,
                            color: context.attributes.badge != nil ? LAPalette.yellow : LAPalette.muted)
                        .padding(.top, 8).padding(.trailing, 4)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(alignment: .leading, spacing: 6) {
                        switch phase {
                        case .running: LARuler(minutes: minutes, range: range)
                        case .stopped: LARuler(minutes: minutes, fraction: state.developed ?? 0)
                        case .done: LARuler(minutes: minutes, fraction: 1)
                        }
                        Text(context.attributes.badge.map { "Planned block · \($0)" } ?? "Free block · \(focusLength(Double(context.attributes.minutes) * 60))")
                            .font(.system(size: 12)).foregroundStyle(LAPalette.muted)
                    }
                    .padding(.horizontal, 14).padding(.bottom, 4)
                }
            } compactLeading: {
                if phase == .running {
                    ProgressView(timerInterval: range, countsDown: false) { EmptyView() } currentValueLabel: { EmptyView() }
                        .progressViewStyle(.circular).tint(LAPalette.red)
                } else {
                    Image(systemName: phase == .done ? "checkmark.circle.fill" : "pause.circle.fill").foregroundStyle(LAPalette.red)
                }
            } compactTrailing: {
                if phase == .running {
                    Text(timerInterval: range, countsDown: true)
                        .font(.focusNumber(15)).monospacedDigit()
                        .frame(width: minutes >= 60 ? 66 : 52, alignment: .trailing)
                } else {
                    Text(phase == .done ? "Done" : "\(minutes)m").font(.focusNumber(15))
                }
            } minimal: {
                if phase == .running {
                    ProgressView(timerInterval: range, countsDown: false) { EmptyView() } currentValueLabel: { EmptyView() }
                        .progressViewStyle(.circular).tint(LAPalette.red)
                } else {
                    Image(systemName: phase == .done ? "checkmark" : "pause.fill").foregroundStyle(LAPalette.red)
                }
            }
        }
    }
}
