import SwiftUI
import SeukkuKit

// G1+ · New goal (focus plan + pack) and G5 · Goal calendar, from Figma "v0.3 MTA · Goals · Stickers"
// and "v0.7 Goal · Plan · Parts".

// MARK: - G1+ New goal

struct GoalSetupView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var title = ""
    /// By when: a day, and a time on it (or any time that day, which means by its end).
    @State private var day = Date.now
    @State private var time = Date.now
    @State private var anyTime = false
    @State private var open: DeadlinePart?
    /// Set once the screen has loaded, so filling in a saved goal doesn't replace its plan and pack.
    @State private var ready = false
    enum DeadlinePart { case date, time }
    @State private var plan: FocusPlan?
    @State private var packID = ShopCatalog.focusPacks[0].id
    @State private var editingPlan = false
    @State private var loaded = false
    @FocusState private var titleFocused: Bool

    private var deadline: Date {
        let cal = Calendar.current
        if anyTime { return cal.date(bySettingHour: 23, minute: 59, second: 0, of: day) ?? day }
        let t = cal.dateComponents([.hour, .minute], from: time)
        return cal.date(bySettingHour: t.hour ?? 21, minute: t.minute ?? 0, second: 0, of: day) ?? day
    }
    /// The kind of plan is worked out from how far away the deadline is.
    private var horizon: GoalHorizon { GoalHorizon.inferred(deadline: deadline, now: .now) }
    private var draftGoal: FocusGoal { FocusGoal(id: model.goal?.id ?? UUID(), title: title, horizon: horizon, deadline: deadline, packID: packID) }
    private var blocks: [PlannedSession] { plan?.sessions() ?? [] }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Text("Goal").mtaLabel()
                TextField("What's the goal?", text: $title, axis: .vertical)
                    .font(.system(size: 30, weight: .bold))
                    .focused($titleFocused)
                    .padding(.top, 8)

                HStack(alignment: .firstTextBaseline) {
                    Text("By when").mtaLabel()
                    Spacer()
                    Text(dLabel).font(.system(size: 11, weight: .bold)).foregroundStyle(MTA.red)
                }
                .padding(.top, 24)

                // Date on the left, time on the right (Figma "G1 v2 · By when: date + time").
                HStack(spacing: MTA.gutter) {
                    deadlineCard(.date, value: day.formatted(.dateTime.month(.abbreviated).day()),
                                 label: day.formatted(.dateTime.weekday(.wide)).uppercased(), icon: "calendar")
                    deadlineCard(.time, value: anyTime ? "Any time" : time.formatted(date: .omitted, time: .shortened),
                                 label: anyTime ? "BY END OF DAY" : "TIME", icon: "clock")
                }
                .padding(.top, 8)

                if open == .date {
                    DatePicker("Date", selection: $day, in: Calendar.current.startOfDay(for: .now)..., displayedComponents: .date)
                        .datePickerStyle(.graphical)
                        .labelsHidden()
                        .tint(MTA.ink)
                        .padding(8)
                        .background(RoundedRectangle(cornerRadius: MTA.cardRadius).fill(.white))
                        .padding(.top, 12)
                        .transition(.opacity.combined(with: .move(edge: .top)))
                }
                if open == .time {
                    VStack(spacing: 0) {
                        DatePicker("Time", selection: $time, displayedComponents: .hourAndMinute)
                            .datePickerStyle(.wheel)
                            .labelsHidden()
                            .disabled(anyTime)
                            .opacity(anyTime ? 0.35 : 1)
                            // Full natural height: a clipped wheel still takes touches below its clip, over the switch.
                        Rectangle().fill(MTA.divider).frame(height: 1).padding(.horizontal, 16)
                        Toggle(isOn: $anyTime.animation(.snappy)) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Any time that day").font(.system(size: 16, weight: .semibold))
                                Text("Due by the end of \(day.formatted(.dateTime.month(.abbreviated).day()))")
                                    .font(.system(size: 13)).foregroundStyle(MTA.inkSoft)
                            }
                        }
                        .tint(MTA.newBlue)
                        .padding(.horizontal, 18).padding(.vertical, 12)
                    }
                    .background(RoundedRectangle(cornerRadius: MTA.cardRadius).fill(.white))
                    .padding(.top, 12)
                    .transition(.opacity.combined(with: .move(edge: .top)))
                }
                Color.clear.frame(height: 0)
                    .onChange(of: deadline) { _, _ in if ready { resuggest() } }

                Text("Focus plan").mtaLabel().padding(.top, 24)
                Button { editingPlan = true } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(plan?.summary() ?? "Set a deadline first").font(.system(size: 16, weight: .semibold))
                            Text("\(blocks.count) blocks · each one is locked").font(.system(size: 14)).opacity(0.7)
                        }
                        Spacer()
                        Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold))
                    }
                    .foregroundStyle(.white)
                    .padding(18)
                    .background(RoundedRectangle(cornerRadius: MTA.cardRadius).fill(.black))
                }
                .buttonStyle(.plain)
                .disabled(plan == nil)
                .padding(.top, 8)

                Text("Pack you'll earn").mtaLabel().padding(.top, 24)
                VStack(spacing: 8) {
                    ForEach(ShopCatalog.focusPacks) { pack in
                        packRow(pack)
                    }
                }
                .padding(.top, 8)
                Text("One sticker per planned block you finish in full.").font(.system(size: 14)).foregroundStyle(MTA.inkSoft).padding(.top, 8)

                Text("Planned blocks are locked: finish each one in full to earn its sticker. Ending early or starting 2 h late earns nothing.")
                    .font(.system(size: 14, weight: .medium))
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 16).fill(MTA.yellow))
                    .padding(.top, 20)
            }
            .padding(.horizontal, MTA.margin)
            .padding(.bottom, 24)
        }
        .scrollDismissesKeyboard(.immediately)
        .safeAreaInset(edge: .bottom) {
            MTAPrimaryButton(title: model.goal == nil ? "Start goal" : "Save goal") {
                guard let plan else { return }
                var p = plan; p.goalID = draftGoal.id
                model.startGoal(draftGoal, plan: p)
                dismiss()
            }
            .disabled(title.trimmingCharacters(in: .whitespaces).isEmpty || blocks.isEmpty)
            .padding(.horizontal, MTA.margin).padding(.vertical, 8)
            .background(MTA.offWhite)
        }
        .background(MTA.offWhite.ignoresSafeArea())
        .navigationTitle(model.goal == nil ? "New goal" : "Goal")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $editingPlan) {
            if let binding = Binding($plan) { PlanEditor(plan: binding).presentationDetents([.medium, .large]) }
        }
        .onAppear(perform: load)
    }

    private func packRow(_ pack: StickerPack) -> some View {
        let on = pack.id == packID
        return Button { packID = pack.id } label: {
            HStack(spacing: 14) {
                Group {
                    if pack.id == ShopCatalog.focusPacks[0].id { PackSheet(earned: 12, popNewest: false) }
                    else { StickerArtView(art: pack.cover, cornerRadius: 12) }
                }
                .frame(width: 56, height: 56)
                .background(RoundedRectangle(cornerRadius: 12).fill(.white))
                VStack(alignment: .leading, spacing: 2) {
                    Text(pack.title).font(.system(size: 16, weight: .semibold))
                    Text("\(model.shop.artist(pack.artistID)?.name ?? "") · \(pack.stickers.count) stickers").font(.system(size: 14)).foregroundStyle(MTA.inkSoft)
                    if pack.stickers.count <= blocks.count {
                        Text("Your plan can complete it").font(.system(size: 13, weight: .bold)).foregroundStyle(MTA.newBlue)
                    }
                }
                Spacer()
            }
            .foregroundStyle(MTA.ink)
            .padding(12)
            .background(RoundedRectangle(cornerRadius: MTA.cardRadius).fill(.white))
            .overlay(RoundedRectangle(cornerRadius: MTA.cardRadius).stroke(on ? MTA.ink : .clear, lineWidth: 2))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    /// One of the two By-when cards. The open one turns black.
    private func deadlineCard(_ part: DeadlinePart, value: String, label: String, icon: String) -> some View {
        let on = open == part
        return Button {
            withAnimation(.snappy) { open = on ? nil : part }
        } label: {
            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .top) {
                    Text(value).font(.system(size: 26, weight: .bold)).lineLimit(1).minimumScaleFactor(0.6)
                    Spacer(minLength: 4)
                    Image(systemName: icon).font(.system(size: 15))
                }
                Text(label).font(.system(size: 11, weight: .bold))
            }
            .foregroundStyle(on ? .white : MTA.ink)
            .padding(12)
            .frame(maxWidth: .infinity, minHeight: 74, alignment: .topLeading)
            .background(RoundedRectangle(cornerRadius: 12).fill(on ? Color.black : Color.clear))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(.black, lineWidth: 1.5))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(part == .date ? "Date, \(value)" : "Time, \(value)")
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    /// "D-6", or for a deadline today "TODAY · 3 H LEFT".
    private var dLabel: String {
        let cal = Calendar.current
        if cal.isDateInToday(deadline) {
            let h = max(0, Int((deadline.timeIntervalSinceNow / 3600).rounded()))
            return "TODAY · \(h) H LEFT"
        }
        let d = cal.dateComponents([.day], from: cal.startOfDay(for: .now), to: cal.startOfDay(for: deadline)).day ?? 0
        return "D-\(max(0, d))"
    }

    /// Opens with the current goal, or with the countdown as a D-day goal.
    private func load() {
        guard !loaded else { return }
        loaded = true
        if let g = model.goal, let p = model.plan, g.deadline > .now {
            title = g.title; packID = g.packID; plan = p
            setDeadline(g.deadline)
        } else {
            title = model.goal?.title ?? model.countdown.title
            // The countdown's date at 9 PM, or two weeks from today if that has passed.
            let target = model.countdown.targetDate > .now ? model.countdown.targetDate
                : Calendar.current.date(byAdding: .day, value: 14, to: .now) ?? .now
            setDeadline(Calendar.current.date(bySettingHour: 21, minute: 0, second: 0, of: target) ?? target)
            resuggest()
        }
        markReady()
    }

    private func markReady() { DispatchQueue.main.async { ready = true } }

    private func setDeadline(_ d: Date) {
        let cal = Calendar.current
        day = cal.startOfDay(for: d)
        let c = cal.dateComponents([.hour, .minute], from: d)
        anyTime = c.hour == 23 && c.minute == 59
        time = anyTime ? (cal.date(bySettingHour: 21, minute: 0, second: 0, of: d) ?? d) : d
    }

    /// A fresh suggested plan, and the biggest pack that plan can complete.
    private func resuggest() {
        let p = FocusPlan.suggested(for: draftGoal, from: .now)
        plan = p
        if let pack = PackProgress.suggestedPack(for: p.sessions().count, in: ShopCatalog.focusPacks) { packID = pack.id }
    }
}

/// Change the plan: days, length, blocks per day, start time.
struct PlanEditor: View {
    @Binding var plan: FocusPlan
    private let dayLetters = ["S", "M", "T", "W", "T", "F", "S"]

    var body: some View {
        NavigationStack {
            Form {
                Section("Days") {
                    HStack {
                        ForEach(1...7, id: \.self) { d in
                            let on = plan.weekdays.contains(d)
                            Button {
                                if on, plan.weekdays.count > 1 { plan.weekdays.remove(d) } else { plan.weekdays.insert(d) }
                            } label: {
                                Text(dayLetters[d - 1]).font(.system(size: 15, weight: .semibold))
                                    .foregroundStyle(on ? .white : MTA.ink)
                                    .frame(width: 36, height: 36)
                                    .background(Circle().fill(on ? MTA.ink : Color(hex: "EDEDED")))
                            }
                            .buttonStyle(.plain)
                            .frame(maxWidth: .infinity)
                        }
                    }
                }
                Section {
                    Stepper("Length: \(plan.minutesPerSession) min", value: $plan.minutesPerSession, in: 10...120, step: 5)
                    Stepper("Blocks a day: \(plan.sessionsPerDay)", value: $plan.sessionsPerDay, in: 1...4)
                    DatePicker("Starts at", selection: startTime, displayedComponents: .hourAndMinute)
                } footer: {
                    Text("\(plan.sessions().count) blocks · \(plan.summary())")
                }
            }
            .navigationTitle("Focus plan")
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    private var startTime: Binding<Date> {
        Binding(get: { Calendar.current.date(byAdding: .minute, value: plan.startMinute, to: Calendar.current.startOfDay(for: .now)) ?? .now },
                set: { let c = Calendar.current.dateComponents([.hour, .minute], from: $0); plan.startMinute = (c.hour ?? 0) * 60 + (c.minute ?? 0) })
    }
}

// MARK: - G5 Goal calendar (v2: goal bar, month, tap a day → its plan)

struct GoalCalendarView: View {
    @Environment(AppModel.self) private var model
    var openGoal: () -> Void
    var openCamera: () -> Void = {}
    var openPack: () -> Void = {}
    var openFocus: () -> Void = {}
    @State private var month = Calendar.current.dateInterval(of: .month, for: .now)?.start ?? .now
    @State private var selected = Calendar.current.startOfDay(for: .now)

    var body: some View {
        TimelineView(.everyMinute) { ctx in
            let now = ctx.date
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    goalBar(now: now)
                    monthCard(now: now)
                    DayLegend()
                    Text(dayTitle(now: now)).mtaLabel().padding(.top, 6)
                    AgendaList(items: model.agenda(for: selected, now: now), onStart: start, onOpen: open)
                        .background(RoundedRectangle(cornerRadius: MTA.cardRadius).fill(.white))
                    if model.goal == nil {
                        MTAPrimaryButton(title: "Set a goal", action: openGoal).padding(.top, 8)
                    }
                }
                .padding(.horizontal, MTA.margin)
                .padding(.bottom, 24)
            }
        }
        .background(MTA.offWhite.ignoresSafeArea())
        .navigationTitle("Calendar")
        .navigationBarTitleDisplayMode(.inline)
    }

    /// The slim black goal bar: D-count, title, plan and stickers (replaces the big poster).
    private func goalBar(now: Date) -> some View {
        let deadline = model.goal?.deadline ?? model.countdown.targetDate
        let left = Calendar.current.dateComponents([.day], from: Calendar.current.startOfDay(for: now),
                                                   to: Calendar.current.startOfDay(for: deadline)).day ?? 0
        let d = left == 0 ? "D-Day" : left > 0 ? "D-\(left)" : "D+\(-left)"
        let sub: String = {
            guard let plan = model.plan else { return "\(model.snapStreak) day snap streak" }
            let pack = model.goalPack
            return "\(plan.summary()) · \(model.packProgress?.collected ?? 0)/\(pack?.stickers.count ?? 0) stickers"
        }()
        return Button(action: openGoal) {
            HStack(spacing: 14) {
                Text(d).font(.system(size: 30, weight: .bold)).tracking(-0.3).monospacedDigit()
                VStack(alignment: .leading, spacing: 2) {
                    Text((model.goal?.title ?? model.countdown.title).uppercased()).mtaLabel(.white).lineLimit(1)
                    Text(sub).font(.system(size: 13)).opacity(0.75).lineLimit(1)
                }
                Spacer(minLength: 0)
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 18).padding(.vertical, 14)
            .background(RoundedRectangle(cornerRadius: MTA.cardRadius).fill(.black))
        }
        .buttonStyle(.plain)
    }

    private func monthCard(now: Date) -> some View {
        let cal = Calendar.current
        let days = monthDays(cal)
        return VStack(spacing: 10) {
            HStack {
                Button { shift(-1) } label: { Image(systemName: "chevron.left").frame(width: 44, height: 32) }
                Spacer()
                Text(month.formatted(.dateTime.month(.wide).year()).uppercased()).font(.system(size: 13, weight: .bold))
                Spacer()
                Button { shift(1) } label: { Image(systemName: "chevron.right").frame(width: 44, height: 32) }
            }
            .buttonStyle(.plain)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 7), spacing: 10) {
                ForEach(Array(["S", "M", "T", "W", "T", "F", "S"].enumerated()), id: \.offset) { _, d in
                    Text(d).font(.system(size: 11, weight: .bold)).foregroundStyle(MTA.inkSoft)
                }
                ForEach(Array(days.enumerated()), id: \.offset) { _, day in
                    if let day {
                        Button { withAnimation(.snappy) { selected = cal.startOfDay(for: day) } } label: {
                            DayDot(day: day, mark: model.dayMark(day, now: now), selected: cal.isDate(day, inSameDayAs: selected))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(day.formatted(date: .complete, time: .omitted))
                        .accessibilityAddTraits(cal.isDate(day, inSameDayAs: selected) ? .isSelected : [])
                    } else {
                        Color.clear.frame(height: 36)
                    }
                }
            }
        }
        .padding(16)
        .background(RoundedRectangle(cornerRadius: MTA.cardRadius).fill(.white))
        .gesture(DragGesture(minimumDistance: 30).onEnded { v in shift(v.translation.width < 0 ? 1 : -1) })
        .sensoryFeedback(.selection, trigger: selected)
    }

    private func dayTitle(now: Date) -> String {
        let cal = Calendar.current
        let base = selected.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day())
        let n = cal.dateComponents([.day], from: cal.startOfDay(for: now), to: selected).day ?? 0
        return switch n {
        case 0: "Today · \(base)"
        case 1: "\(base) · tomorrow"
        case 2...: "\(base) · \(n) days away"
        default: "\(base) · \(-n) days ago"
        }
    }

    private func start(_ item: AgendaItem) {
        if case .block(let block) = item.kind { Task { await model.startPlannedBlock(block); openFocus() } } else { openFocus() }
    }

    private func open(_ item: AgendaItem) {
        switch item.kind {
        case .snap: openCamera()
        case .block: openPack()
        case .deadline: openGoal()
        case .freeFocus: openFocus()
        }
    }

    private func monthDays(_ cal: Calendar) -> [Date?] {
        guard let range = cal.range(of: .day, in: .month, for: month) else { return [] }
        let lead = cal.component(.weekday, from: month) - 1
        return Array(repeating: nil, count: lead) + range.compactMap { cal.date(byAdding: .day, value: $0 - 1, to: month) }
    }

    private func shift(_ by: Int) {
        if let m = Calendar.current.date(byAdding: .month, value: by, to: month) { withAnimation(.snappy) { month = m } }
    }
}
