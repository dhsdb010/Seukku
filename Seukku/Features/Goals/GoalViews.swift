import SwiftUI
import SeukkuKit

// G1+ · New goal (focus plan + pack) and G5 · Goal calendar, from Figma "v0.3 MTA · Goals · Stickers"
// and "v0.7 Goal · Plan · Parts".

// MARK: - G1+ New goal

struct GoalSetupView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var title = ""
    @State private var horizon = GoalHorizon.dDay
    @State private var deadline = Date.now
    @State private var plan: FocusPlan?
    @State private var packID = ShopCatalog.focusPacks[0].id
    @State private var editingPlan = false
    @State private var loaded = false
    @FocusState private var titleFocused: Bool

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

                Text("By when").mtaLabel().padding(.top, 24)
                ScrollViewReader { proxy in
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(GoalHorizon.allCases, id: \.self) { h in
                            ChipView(title: h.title, isSelected: h == horizon) {
                                horizon = h
                                if h != .dDay && h != .tHour { deadline = h.defaultDeadline(from: .now) }
                                if h == .tHour { deadline = Calendar.current.date(byAdding: .hour, value: 2, to: .now) ?? .now }
                                resuggest()
                            }
                            .id(h)
                        }
                    }
                    .padding(.horizontal, MTA.margin)
                }
                .onAppear { proxy.scrollTo(horizon, anchor: .center) }
                }
                .padding(.horizontal, -MTA.margin)
                .padding(.top, 8)

                HStack(spacing: MTA.gutter) {
                    ZStack(alignment: .topLeading) {
                        RoundedRectangle(cornerRadius: 12).stroke(.black, lineWidth: 1.5)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(deadline.formatted(horizon == .tHour ? .dateTime.hour().minute() : .dateTime.month(.abbreviated).day()))
                                .font(.system(size: 26, weight: .bold))
                            Text(deadline.formatted(.dateTime.weekday(.wide)).uppercased()).mtaLabel()
                        }
                        .padding(12)
                        DatePicker("Deadline", selection: $deadline, in: Date.now...,
                                   displayedComponents: horizon == .tHour ? [.hourAndMinute] : [.date])
                            .labelsHidden().opacity(0.011)         // invisible, but still takes taps: the whole card opens the picker
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                    .frame(height: 74)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(daysLeftText).font(.system(size: 26, weight: .bold))
                        Text(horizon == .tHour ? (daysLeftText == "1" ? "HOUR FROM NOW" : "HOURS FROM NOW")
                             : (daysLeftText == "1" ? "DAY FROM TODAY" : "DAYS FROM TODAY")).mtaLabel(.white)
                    }
                    .foregroundStyle(.white)
                    .padding(12)
                    .frame(maxWidth: .infinity, minHeight: 74, alignment: .topLeading)
                    .background(RoundedRectangle(cornerRadius: 12).fill(.black))
                }
                .padding(.top, 12)
                .onChange(of: deadline) { _, _ in resuggest() }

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

    private var daysLeftText: String {
        if horizon == .tHour { return "\(max(0, Int((deadline.timeIntervalSinceNow / 3600).rounded())))" }
        let cal = Calendar.current
        return "\(max(0, cal.dateComponents([.day], from: cal.startOfDay(for: .now), to: cal.startOfDay(for: deadline)).day ?? 0))"
    }

    /// Opens with the current goal, or with the countdown as a D-day goal.
    private func load() {
        guard !loaded else { return }
        loaded = true
        if let g = model.goal, let p = model.plan {
            title = g.title; horizon = g.horizon; deadline = g.deadline; packID = g.packID; plan = p
        } else {
            title = model.countdown.title
            horizon = .dDay
            deadline = model.countdown.targetDate
            resuggest()
        }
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

// MARK: - G5 Goal calendar

struct GoalCalendarView: View {
    @Environment(AppModel.self) private var model
    var openGoal: () -> Void
    @State private var month = Calendar.current.dateInterval(of: .month, for: .now)?.start ?? .now

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                poster
                calendarCard
                HStack(spacing: 14) {
                    legend(MTA.ink.opacity(0.0), ring: Color(hex: "1F8F3A"), fill: Color(hex: "1F8F3A"), "done")
                    legend(.clear, ring: Color(hex: "BDBDBD"), fill: Color(hex: "D9D9D9"), "missed")
                    legend(.clear, ring: MTA.newBlue, fill: MTA.newBlue, "today")
                    if model.goal != nil { legend(.clear, ring: .black, fill: .white, "planned") }
                    legend(.clear, ring: MTA.red, fill: .clear, "deadline")
                }
                .font(.system(size: 12))
                .foregroundStyle(MTA.inkSoft)
                if model.goal == nil {
                    MTAPrimaryButton(title: "Set a goal", action: openGoal)
                }
            }
            .padding(.horizontal, MTA.margin)
            .padding(.bottom, 24)
        }
        .background(MTA.offWhite.ignoresSafeArea())
        .navigationTitle(month.formatted(.dateTime.month(.wide)))
        .navigationBarTitleDisplayMode(.inline)
    }

    /// The blue poster: the goal (or the streak) on a starburst.
    private var poster: some View {
        ZStack {
            RoundedRectangle(cornerRadius: MTA.cardRadius).fill(MTA.newBlue)
            ZStack {
                StickerView(.star, tint: MTA.yellow).frame(width: 170, height: 170)
                Text(model.goal.map { _ in model.countdown.dLabel() } ?? "\(model.snapStreak)")
                    .font(.stickerDisplay(30)).foregroundStyle(.black)
            }
            VStack {
                Spacer()
                Text(model.goal?.title.uppercased() ?? "\(model.snapStreak) DAY SNAP STREAK")
                    .mtaLabel(.white).frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(16)
        }
        .frame(height: 220)
    }

    private var calendarCard: some View {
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
            let cols = Array(repeating: GridItem(.flexible(), spacing: 6), count: 7)
            LazyVGrid(columns: cols, spacing: 6) {
                ForEach(Array(["S", "M", "T", "W", "T", "F", "S"].enumerated()), id: \.offset) { _, d in
                    Text(d).font(.system(size: 12, weight: .bold)).foregroundStyle(MTA.inkSoft)
                }
                ForEach(Array(days.enumerated()), id: \.offset) { _, day in
                    if let day { dayCell(day) } else { Color.clear.frame(height: 36) }
                }
            }
        }
        .padding(16)
        .background(RoundedRectangle(cornerRadius: MTA.cardRadius).fill(.white))
        .gesture(DragGesture(minimumDistance: 30).onEnded { v in shift(v.translation.width < 0 ? 1 : -1) })
    }

    private func dayCell(_ day: Date) -> some View {
        let mark = model.dayMark(day)
        let n = Calendar.current.component(.day, from: day)
        let (fill, ring, ink): (Color, Color, Color) = switch mark {
        case .done: (Color(hex: "1F8F3A"), Color(hex: "1F8F3A"), .white)
        case .missed: (Color(hex: "D9D9D9"), Color(hex: "D9D9D9"), MTA.inkSoft)
        case .today: (MTA.newBlue, MTA.newBlue, .white)
        case .deadline: (.white, MTA.red, MTA.red)
        case .planned: (.white, .black, .black)
        case .none: (.white, Color(hex: "E0E0E0"), MTA.inkSoft)
        }
        return Text("\(n)").font(.system(size: 13, weight: .semibold)).foregroundStyle(ink)
            .frame(width: 36, height: 36)
            .background(Circle().fill(fill))
            .overlay(Circle().stroke(ring, lineWidth: mark == .deadline ? 2 : 1))
            .frame(maxWidth: .infinity)
            .accessibilityLabel("\(day.formatted(date: .abbreviated, time: .omitted)), \(String(describing: mark))")
    }

    private func legend(_ unused: Color, ring: Color, fill: Color, _ label: String) -> some View {
        HStack(spacing: 4) {
            Circle().fill(fill).overlay(Circle().stroke(ring, lineWidth: 1.5)).frame(width: 10, height: 10)
            Text(label)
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
