import Foundation

// Goals → focus plans → planned blocks → a sticker pack (design/FOCUS_PLAN.md).
//
// You set a goal with a horizon (this year, this month, this week, today, a D-day, or a deadline hour).
// Seukku suggests a plan ("every day, 1 h at 7 PM for 2 weeks") and a focus pack to earn. It reminds you at
// each planned time, and each planned block finished in full adds the pack's next sticker to your book.

public enum GoalHorizon: String, Codable, CaseIterable, Sendable {
    case year, month, week, day, dDay, tHour

    public var title: String {
        switch self {
        case .year: "This year"
        case .month: "This month"
        case .week: "This week"
        case .day: "Today"
        case .dDay: "D-day"
        case .tHour: "By an hour"
        }
    }

    /// The kind of plan a deadline calls for, from how far away it is (the New goal screen only asks for a
    /// date and time): later today → back-to-back blocks; today → two blocks; up to 2 weeks → every day;
    /// up to 2 months → weekdays; further → three days a week.
    public static func inferred(deadline: Date, now: Date, calendar: Calendar = .current) -> GoalHorizon {
        if calendar.isDate(deadline, inSameDayAs: now) {
            return deadline.timeIntervalSince(now) <= 6 * 3600 ? .tHour : .day
        }
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: now), to: calendar.startOfDay(for: deadline)).day ?? 0
        switch days {
        case ...14: return .dDay
        case ...62: return .month
        default: return .year
        }
    }

    /// The default deadline for a horizon, counted from `now` (D-day and T-hour are picked by the user).
    public func defaultDeadline(from now: Date, calendar: Calendar = .current) -> Date {
        let c = calendar
        switch self {
        case .year: return c.date(from: DateComponents(year: c.component(.year, from: now) + 1)) ?? now
        case .month: return c.dateInterval(of: .month, for: now)?.end ?? now
        case .week: return c.dateInterval(of: .weekOfYear, for: now)?.end ?? now
        case .day, .tHour: return c.dateInterval(of: .day, for: now)?.end ?? now
        case .dDay: return c.date(byAdding: .day, value: 14, to: c.startOfDay(for: now)) ?? now
        }
    }
}

public struct FocusGoal: Codable, Hashable, Identifiable, Sendable {
    public var id: UUID
    public var title: String
    public var horizon: GoalHorizon
    public var deadline: Date
    /// The focus pack this goal earns, one sticker per planned block (`ShopCatalog.focusPacks`).
    public var packID: String
    public init(id: UUID = UUID(), title: String, horizon: GoalHorizon, deadline: Date, packID: String) {
        self.id = id; self.title = title; self.horizon = horizon; self.deadline = deadline; self.packID = packID
    }
}

/// One block on the plan: when it should start and how long it is.
public struct PlannedSession: Codable, Hashable, Identifiable, Sendable {
    public var id: String            // stable: plan id + start time, so parts survive regenerating the list
    public var start: Date
    public var minutes: Int
    public var end: Date { start.addingTimeInterval(TimeInterval(minutes * 60)) }
}

public struct FocusPlan: Codable, Hashable, Identifiable, Sendable {
    public var id: UUID
    public var goalID: UUID
    /// Length of each block. Fixed for the plan: planned blocks can't be shortened.
    public var minutesPerSession: Int
    /// Blocks per planned day; back-to-back blocks get a 10 min break between them.
    public var sessionsPerDay: Int
    /// Calendar weekdays (1 = Sunday … 7 = Saturday).
    public var weekdays: Set<Int>
    /// When the first block of the day starts, in minutes after midnight.
    public var startMinute: Int
    public var startDay: Date
    public var endDay: Date

    public static let breakMinutes = 10
    public static let everyDay: Set<Int> = Set(1...7)
    public static let weekdaysOnly: Set<Int> = [2, 3, 4, 5, 6]

    public init(id: UUID = UUID(), goalID: UUID, minutesPerSession: Int, sessionsPerDay: Int = 1, weekdays: Set<Int>,
                startMinute: Int, startDay: Date, endDay: Date) {
        self.id = id; self.goalID = goalID
        self.minutesPerSession = FocusDial.clampSession(minutesPerSession)
        self.sessionsPerDay = max(1, min(4, sessionsPerDay))
        self.weekdays = weekdays.isEmpty ? Self.everyDay : weekdays
        self.startMinute = max(0, min(23 * 60 + 59, startMinute)); self.startDay = startDay; self.endDay = endDay
    }

    /// Every planned block from `startDay` until `endDay` (exclusive), skipping blocks that would run past it.
    public func sessions(calendar: Calendar = .current) -> [PlannedSession] {
        var out: [PlannedSession] = []
        var day = calendar.startOfDay(for: startDay)
        while day < endDay, out.count < 400 {
            if weekdays.contains(calendar.component(.weekday, from: day)) {
                for i in 0..<sessionsPerDay {
                    let offset = startMinute + i * (minutesPerSession + Self.breakMinutes)
                    guard let start = calendar.date(byAdding: .minute, value: offset, to: day) else { continue }
                    let s = PlannedSession(id: "\(id.uuidString)-\(Int(start.timeIntervalSince1970))", start: start, minutes: minutesPerSession)
                    if s.end <= endDay { out.append(s) }
                }
            }
            guard let next = calendar.date(byAdding: .day, value: 1, to: day) else { break }
            day = next
        }
        return out
    }

    /// "Every day · 1 h at 7:00 PM · 2 weeks"
    public func summary(calendar: Calendar = .current) -> String {
        let days = weekdays == Self.everyDay ? "Every day" : weekdays == Self.weekdaysOnly ? "Weekdays" : "\(weekdays.count) days a week"
        let length = minutesPerSession % 60 == 0 ? "\(minutesPerSession / 60) h" : "\(minutesPerSession) min"
        let blocks = sessionsPerDay > 1 ? "\(sessionsPerDay) × \(length)" : length
        let at = calendar.date(byAdding: .minute, value: startMinute, to: calendar.startOfDay(for: startDay))
            .map { $0.formatted(date: .omitted, time: .shortened) } ?? ""
        // A plan that ends the day it starts (Today, By an hour) is just "Today".
        if calendar.isDate(startDay, inSameDayAs: endDay.addingTimeInterval(-1)) { return "Today · \(blocks) from \(at)" }
        let span = endDay.timeIntervalSince(calendar.startOfDay(for: startDay))
        if span < 7 * 86_400 {
            let n = max(1, Int((span / 86_400).rounded()))
            return "\(days) · \(blocks) at \(at) · \(n == 1 ? "1 day" : "\(n) days")"
        }
        let weeks = max(1, Int((span / (7 * 86_400)).rounded()))
        return "\(days) · \(blocks) at \(at) · \(weeks == 1 ? "1 week" : "\(weeks) weeks")"
    }

    /// A first plan for a goal; the user can change every part of it.
    public static func suggested(for goal: FocusGoal, from now: Date, calendar: Calendar = .current) -> FocusPlan {
        let today = calendar.startOfDay(for: now)
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: today) ?? today
        func plan(_ minutes: Int, _ perDay: Int, _ days: Set<Int>, at hour: Int, from start: Date) -> FocusPlan {
            FocusPlan(goalID: goal.id, minutesPerSession: minutes, sessionsPerDay: perDay, weekdays: days,
                      startMinute: hour * 60, startDay: start, endDay: goal.deadline)
        }
        switch goal.horizon {
        case .year: return plan(45, 1, [2, 4, 6], at: 19, from: tomorrow)          // Mon, Wed, Fri
        case .month: return plan(60, 1, weekdaysOnly, at: 19, from: tomorrow)
        case .week, .dDay: return plan(60, 1, everyDay, at: 19, from: tomorrow)    // "1 h every day"
        case .day:
            // Two 50-minute blocks starting at the next full hour.
            let hour = min(22, calendar.component(.hour, from: now) + 1)
            return plan(50, 2, everyDay, at: hour, from: today)
        case .tHour:
            // 25-minute blocks back to back (with breaks) until the deadline hour.
            let startMin = calendar.component(.hour, from: now) * 60 + calendar.component(.minute, from: now) + 5
            let left = Int(goal.deadline.timeIntervalSince(now) / 60) - 5
            let blocks = max(1, min(4, (left + breakMinutes) / (25 + breakMinutes)))
            var p = plan(25, blocks, everyDay, at: 0, from: today)
            p.startMinute = startMin
            return p
        }
    }
}

/// A goal's pack, collected one sticker per planned block finished in full.
/// The stickers come in the pack's order. Blocks after the pack is complete add holo copies, from the first again.
public struct PackProgress: Codable, Hashable, Sendable {
    public var packID: String
    public var size: Int
    public private(set) var earned: [String]       // planned session ids, in the order they were earned

    public init(packID: String, size: Int, earned: [String] = []) {
        self.packID = packID; self.size = max(1, size); self.earned = earned
    }

    public var collected: Int { min(earned.count, size) }
    public var isComplete: Bool { earned.count >= size }

    /// Which sticker of the pack the n-th earned block gives (0-based), and whether it's a holo copy.
    public func sticker(at n: Int) -> (index: Int, holo: Bool) { (n % size, n >= size) }
    /// The sticker the next finished block will add (it's the one that develops during that block).
    public var next: (index: Int, holo: Bool) { sticker(at: earned.count) }

    /// Records a finished planned block once. Returns which sticker it earned, or nil if it already counted.
    @discardableResult
    public mutating func add(_ sessionID: String) -> (index: Int, holo: Bool)? {
        guard !earned.contains(sessionID) else { return nil }
        earned.append(sessionID)
        return sticker(at: earned.count - 1)
    }

    /// Whether a block earns a sticker: it's a planned block, started near its time, and run in full.
    public static let earlyStart: TimeInterval = 15 * 60
    public static let lateStart: TimeInterval = 2 * 3600

    public static func earnsSticker(_ block: FocusSession, for planned: PlannedSession, at now: Date) -> Bool {
        guard block.planned?.sessionID == planned.id, block.endedEarlyAt == nil else { return false }
        let startedNearTime = block.startDate >= planned.start.addingTimeInterval(-earlyStart)
            && block.startDate <= planned.start.addingTimeInterval(lateStart)
        return startedNearTime && block.spent(at: now) >= Double(planned.minutes * 60)
    }

    /// The focus pack that best fits a plan: the biggest pack the plan can complete, else the smallest pack.
    public static func suggestedPack(for blocks: Int, in packs: [StickerPack]) -> StickerPack? {
        let fitting = packs.filter { $0.stickers.count <= blocks }
        return fitting.max { $0.stickers.count < $1.stickers.count } ?? packs.min { $0.stickers.count < $1.stickers.count }
    }
}
