import Foundation
import SeukkuKit
import UserNotifications

/// Goals → focus plan → sticker pack (design/FOCUS_PLAN.md). Saved in the App Group as JSON.
extension AppModel {
    private static let goalKey = "focusGoal", planKey = "focusPlan", packKey = "focusPackProgress"
    private var defaults: UserDefaults? { UserDefaults(suiteName: SharedStore.appGroupID) }

    func loadGoal() {
        let d = defaults, dec = JSONDecoder()
        goal = d?.data(forKey: Self.goalKey).flatMap { try? dec.decode(FocusGoal.self, from: $0) }
        plan = d?.data(forKey: Self.planKey).flatMap { try? dec.decode(FocusPlan.self, from: $0) }
        packProgress = d?.data(forKey: Self.packKey).flatMap { try? dec.decode(PackProgress.self, from: $0) }
    }

    private func saveGoalState() {
        let enc = JSONEncoder()
        defaults?.set(goal.flatMap { try? enc.encode($0) }, forKey: Self.goalKey)
        defaults?.set(plan.flatMap { try? enc.encode($0) }, forKey: Self.planKey)
        defaults?.set(packProgress.flatMap { try? enc.encode($0) }, forKey: Self.packKey)
    }

    /// The goal's focus pack (free, earned one sticker per planned block).
    var goalPack: StickerPack? { goal.flatMap { g in ShopCatalog.focusPacks.first { $0.id == g.packID } } }

    /// Starts a goal with its plan. Replaces the current goal; a new pack starts empty unless it's the same pack.
    func startGoal(_ goal: FocusGoal, plan: FocusPlan) {
        let size = ShopCatalog.focusPacks.first { $0.id == goal.packID }?.stickers.count ?? 12
        if packProgress?.packID != goal.packID { packProgress = PackProgress(packID: goal.packID, size: size) }
        self.goal = goal
        self.plan = plan
        saveGoalState()
        Task { await scheduleBlockReminders() }
    }

    /// The next planned block that hasn't been earned and can still be started (up to 2 h late).
    func nextPlannedBlock(after now: Date = .now) -> PlannedSession? {
        let earned = Set(packProgress?.earned ?? [])
        return plan?.sessions().first { !earned.contains($0.id) && $0.start.addingTimeInterval(PackProgress.lateStart) > now }
    }

    /// Whether a planned block can be started now (from 15 min before its time to 2 h after).
    func canStart(_ block: PlannedSession, now: Date = .now) -> Bool {
        now >= block.start.addingTimeInterval(-PackProgress.earlyStart) && now <= block.start.addingTimeInterval(PackProgress.lateStart)
    }

    /// Starts a planned block: locked to the plan's length, developing the pack's next sticker.
    func startPlannedBlock(_ block: PlannedSession) async {
        guard let plan, let pack = goalPack else { return }
        let next = pack.stickers[(packProgress?.next.index ?? 0) % max(1, pack.stickers.count)]
        let reward = FocusReward(shape: next.art.shape, tint: next.art.tint)
        let ref = FocusSession.PlannedRef(planID: plan.id, sessionID: block.id, minutes: block.minutes)
        await startFocus(minutes: block.minutes, style: FocusStyle.preferred, reward: reward, planned: ref)
    }

    /// Opens from a reminder: seukku://focus?block=<planned session id>.
    func startPlannedBlock(id: String, now: Date = .now) async {
        guard let block = plan?.sessions().first(where: { $0.id == id }), canStart(block, now: now) else { return }
        await startPlannedBlock(block)
    }

    func awardPackSticker(for blockID: String, now: Date) {
        guard var progress = packProgress, let pack = goalPack, let won = progress.add(blockID) else { return }
        packProgress = progress
        let st = pack.stickers[won.index]
        stickers.insert(CollectedSticker(shape: st.art.shape, tint: st.art.tint, date: now,
                                         prompt: "\(pack.title) · \(won.index + 1)", fromName: "Focus pack",
                                         holo: won.holo), at: 0)
        saveGoalState()
    }

    // MARK: Calendar (G5)

    enum DayMark { case done, missed, planned, today, deadline, none }

    /// What a day shows on the goal calendar: a block earned, a planned block missed, still to come, or the deadline.
    func dayMark(_ day: Date, now: Date = .now, calendar: Calendar = .current) -> DayMark {
        guard let goal, let plan else {
            // No goal yet: the calendar shows Daily Snap days.
            if stickers.contains(where: { calendar.isDate($0.date, inSameDayAs: day) }) { return .done }
            return calendar.isDate(day, inSameDayAs: now) ? .today : .none
        }
        if calendar.isDate(day, inSameDayAs: goal.deadline) { return .deadline }
        let blocks = plan.sessions(calendar: calendar).filter { calendar.isDate($0.start, inSameDayAs: day) }
        let earned = Set(packProgress?.earned ?? [])
        if !blocks.isEmpty, blocks.allSatisfy({ earned.contains($0.id) }) { return .done }
        if calendar.isDate(day, inSameDayAs: now) { return .today }
        guard !blocks.isEmpty else { return .none }
        return day < calendar.startOfDay(for: now) ? .missed : .planned
    }

    // MARK: Reminders

    /// A reminder 5 minutes before each of the next planned blocks (iOS keeps at most 64 pending).
    func scheduleBlockReminders(now: Date = .now) async {
        let center = UNUserNotificationCenter.current()
        let pending = await center.pendingNotificationRequests().map(\.identifier).filter { $0.hasPrefix("block-") }
        center.removePendingNotificationRequests(withIdentifiers: pending)
        guard let goal, let plan else { return }
        let packTitle = goalPack?.title ?? "your pack"
        var n = packProgress?.earned.count ?? 0
        for block in plan.sessions().filter({ $0.start > now }).prefix(20) {
            n += 1
            let content = UNMutableNotificationContent()
            content.title = "Focus · \(goal.title)"
            let length = block.minutes % 60 == 0 ? "\(block.minutes / 60) h" : "\(block.minutes) min"
            content.body = "\(length) block at \(block.start.formatted(date: .omitted, time: .shortened)) · sticker \(n) of \(packTitle). Tap to start."
            content.sound = .default
            content.userInfo = ["url": "seukku://focus?block=\(block.id)"]
            let fire = block.start.addingTimeInterval(-5 * 60)
            let comps = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: fire)
            let request = UNNotificationRequest(identifier: "block-\(block.id)", content: content,
                                                trigger: UNCalendarNotificationTrigger(dateMatching: comps, repeats: false))
            try? await center.add(request)
        }
    }
}
