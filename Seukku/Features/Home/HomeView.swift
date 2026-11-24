import SwiftUI
import SeukkuKit

/// 01 Home: v0.9 MTA (Figma "v0.8 App · MTA screens + UI flow", frame "01 Home · v0.9 · calendar block").
/// Title, sync label, Lock preview (cols 1–2) beside two black stat cards (cols 3–4), the calendar block
/// (this week + today's agenda), the other rows, and one New Blue action.
/// Redrawn once a minute so the D-count and the agenda stay right when the day changes with the app open.
struct HomeView: View {
    @Environment(AppModel.self) private var model
    var openStudio: () -> Void
    var openCountdown: () -> Void
    var openStickerBook: () -> Void
    var openCamera: () -> Void
    var openSync: () -> Void
    var openFocus: () -> Void
    var openFriends: () -> Void
    var openShop: () -> Void
    var openGoal: () -> Void
    var openCalendar: () -> Void
    var openPack: () -> Void
    @State private var previewHeight: CGFloat = 0

    var body: some View {
        TimelineView(.everyMinute) { ctx in content(now: ctx.date) }
    }

    private func content(now: Date) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                header

                Text(syncedLabel).mtaLabel().padding(.top, 18)

                HStack(alignment: .top, spacing: MTA.gutter) {
                    Button(action: openStudio) {
                        LockScreenView()
                            .clipShape(RoundedRectangle(cornerRadius: MTA.cardRadius))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Your Lock Screen. Opens Studio.")
                    .containerRelativeFrame(.horizontal) { w, _ in MTA.span(2, in: w) }
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { previewHeight = $0 }

                    VStack(spacing: 16) {
                        Button(action: openGoal) {
                            MTAStatCard(letter: "D", color: MTA.red, value: model.countdown.dLabel(from: now),
                                        label: countdownParts.label, subline: countdownParts.subline)
                        }
                        .buttonStyle(.plain)
                        .accessibilityHint("Open the goal")

                        Button(action: openCalendar) {
                            MTAStatCard(letter: "S", color: MTA.pink, value: "\(model.snapStreak)",
                                        label: "Day streak", subline: "Next Snap \(snapWindow)")
                        }
                        .buttonStyle(.plain)
                        .accessibilityHint("Open the calendar")
                    }
                    .frame(height: previewHeight > 0 ? previewHeight : nil)
                    .containerRelativeFrame(.horizontal) { w, _ in MTA.span(2, in: w) }
                }
                .padding(.top, 10)

                HStack(alignment: .firstTextBaseline) {
                    Text("This week").mtaLabel()
                    Spacer()
                    MTALinkButton(title: "Month ›", action: openCalendar)
                }
                .padding(.top, 14)

                calendarBlock(now: now)

                MTAListCard {
                    MTAListRow(letter: "S", color: MTA.pink, title: "Sticker Book",
                               subtitle: stickerSubtitle, action: openPack)
                    MTAListRow(letter: "F", color: MTA.yellow, letterColor: MTA.ink, title: "Friends",
                               subtitle: "Shows from close friends", divider: true, action: openFriends)
                    MTAListRow(letter: "M", color: MTA.ink, title: "Sticker Shop",
                               subtitle: "Stickers and packs from artists", divider: true, action: openShop)
                }
                .padding(.top, 16)
            }
            .padding(.horizontal, MTA.margin)
            .padding(.bottom, 24)
        }
        .scrollBounceBehavior(.basedOnSize)
        .safeAreaInset(edge: .bottom) {
            MTAPrimaryButton(title: "Edit in Studio", action: openStudio)
                .padding(.horizontal, MTA.margin)
                .padding(.bottom, 8)
                .background(MTA.offWhite)
        }
        .background(MTA.offWhite.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 4) {
            Text("Seukku").font(.system(size: 30, weight: .bold)).foregroundStyle(MTA.ink)
                .accessibilityAddTraits(.isHeader)
            Spacer()
            headerIcon("bag", label: "Sticker Shop", action: openShop)
            headerIcon("gearshape", label: "Lock Screen sync", action: openSync)
                .padding(.trailing, -11)  // glyph on the 30 pt margin, hit area inward
        }
        .padding(.top, 14)
    }

    private func headerIcon(_ name: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: name).font(.system(size: 20)).foregroundStyle(MTA.ink)
                .frame(width: 44, height: 44).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    /// "Final exam · Calculus" → label FINAL EXAM, subline "Calculus · Nov 28" (as in Figma).
    private var countdownParts: (label: String, subline: String) {
        let date = model.countdown.targetDate.formatted(.dateTime.month(.abbreviated).day())
        let parts = model.countdown.title.components(separatedBy: " · ")
        guard parts.count > 1 else { return (model.countdown.title, date) }
        return (parts[0], parts.dropFirst().joined(separator: " · ") + " · " + date)
    }

    // MARK: Calendar block (this week + today's agenda)

    private func calendarBlock(now: Date) -> some View {
        let cal = Calendar.current
        let week = cal.dateInterval(of: .weekOfYear, for: now)?.start ?? now
        let days = (0..<7).compactMap { cal.date(byAdding: .day, value: $0, to: week) }
        var items = model.agenda(for: now, now: now)
        if let s = model.focus, s.isRunning(at: now) {
            // A block that's running comes first, in place of the free "Focus" row.
            items.removeAll { $0.id == "free" }
            items.insert(AgendaItem(id: "running", time: "Now", tint: MTA.ink, title: "Focus · running",
                                    subtitle: "\(Int((s.remaining(at: now) / 60).rounded(.up))) min left · tap to open",
                                    kind: .freeFocus), at: 0)
        }
        return VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 0) {
                ForEach(days, id: \.self) { day in
                    VStack(spacing: 6) {
                        Text(day.formatted(.dateTime.weekday(.narrow))).font(.system(size: 11, weight: .bold)).foregroundStyle(MTA.inkSoft)
                        DayDot(day: day, mark: model.dayMark(day, now: now), size: 38)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .padding(.horizontal, 12).padding(.top, 14).padding(.bottom, 12)
            .contentShape(Rectangle())
            .onTapGesture(perform: openCalendar)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("This week")
            .accessibilityAddTraits(.isButton)

            Rectangle().fill(MTA.divider).frame(height: 1).padding(.horizontal, 16)
            Text("Today · \(now.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day()))")
                .mtaLabel(MTA.inkSoft).padding(.horizontal, 16).padding(.top, 12)
            AgendaList(items: items, onStart: start, onOpen: open)
        }
        .background(RoundedRectangle(cornerRadius: MTA.cardRadius).fill(.white))
        .padding(.top, 8)
    }

    private func start(_ item: AgendaItem) {
        switch item.kind {
        case .block(let block): Task { await model.startPlannedBlock(block); openFocus() }
        default: openFocus()
        }
    }

    private func open(_ item: AgendaItem) {
        switch item.kind {
        case .snap: openCamera()
        case .block: openPack()
        case .deadline: if model.goal == nil { openCountdown() } else { openGoal() }
        case .freeFocus: openFocus()
        }
    }

    private var goalSubtitle: String {
        let pack = model.goalPack
        let have = "\(model.packProgress?.collected ?? 0)/\(pack?.stickers.count ?? 0) stickers"
        guard let next = model.nextPlannedBlock() else { return "Plan done · \(have)" }
        let when = Calendar.current.isDateInToday(next.start)
            ? next.start.formatted(date: .omitted, time: .shortened)
            : next.start.formatted(.dateTime.weekday(.abbreviated).hour().minute())
        return "Next \(when) · \(have)"
    }

    private var stickerSubtitle: String {
        let n = model.stickers.count
        let new = model.stickers.filter { Calendar.current.isDateInToday($0.date) }.count
        let base = n == 1 ? "1 sticker" : "\(n) stickers"
        if let pack = model.goalPack { return "\(base) · \(model.packProgress?.collected ?? 0)/\(pack.stickers.count) \(pack.title)" }
        return new > 0 ? "\(base) · \(new) new" : base
    }

    private func focusSubtitle(at date: Date) -> String {
        if let s = model.focus, s.isRunning(at: date) {
            return "\(FocusSession.clockText(s.remaining(at: date))) left · tap to open"
        }
        return "25 min · start a session"
    }

    private var snapWindow: String {
        let s = model.snapSettings
        func h(_ m: Int) -> String { let hr = m / 60 % 12 == 0 ? 12 : m / 60 % 12; return "\(hr)" }
        let pm = s.windowEndMinute >= 12 * 60 ? "PM" : "AM"
        return "\(h(s.windowStartMinute))–\(h(s.windowEndMinute)) \(pm)"
    }

    /// "Synced" only once the Shortcut has put the design on the Lock Screen.
    private var syncedLabel: String {
        let time: (Date) -> String = { $0.formatted(date: .omitted, time: .shortened) }
        if let applied = model.lastApplied, applied > (model.lastSynced ?? .distantPast) {
            return "Your Lock Screen · saved \(time(applied)), not applied yet"
        }
        if let synced = model.lastSynced { return "Your Lock Screen · synced \(time(synced))" }
        return "Your Lock Screen · not set up yet"
    }
}
