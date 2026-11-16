import Foundation

/// The user's Daily Snap preferences.
public struct SnapSettings: Codable, Hashable, Sendable {
    /// Window start/end as minutes after midnight (e.g. 13:00 = 780).
    public var windowStartMinute: Int
    public var windowEndMinute: Int
    public var isEnabled: Bool

    public init(windowStartMinute: Int = 13 * 60, windowEndMinute: Int = 18 * 60, isEnabled: Bool = true) {
        self.windowStartMinute = windowStartMinute
        self.windowEndMinute = windowEndMinute
        self.isEnabled = isEnabled
    }

    public static let `default` = SnapSettings()
}

/// Picks random notification times. Pure logic so it can be unit-tested;
/// `SnapNotificationScheduler` in the app hands the result to UNUserNotificationCenter.
public enum SnapScheduler {
    /// iOS keeps at most 64 pending local notifications per app; leave room for others.
    public static let maxPending = 60

    public static let prompts = [
        "something blue", "something round", "something cozy", "something tiny",
        "something you made", "your desk right now", "something yellow", "today's snack",
        "something soft", "a shadow", "something old", "a sky color",
    ]

    /// One random time per day inside the window, starting today (skipped if the window already ended) for `days` days.
    /// Days in `excludingDays` (start-of-day dates that already have a pending or delivered snap) are skipped,
    /// and at most `limit` times are returned (pass `maxPending - pendingCount`).
    public static func randomTimes<G: RandomNumberGenerator>(
        settings: SnapSettings,
        days: Int = 14,
        from now: Date = .now,
        calendar: Calendar = .current,
        excludingDays: Set<Date> = [],
        limit: Int = maxPending,
        using rng: inout G
    ) -> [Date] {
        guard settings.isEnabled, settings.windowEndMinute > settings.windowStartMinute, days > 0, limit > 0 else { return [] }
        let today = calendar.startOfDay(for: now)
        let excluded = Set(excludingDays.map { calendar.startOfDay(for: $0) })
        var result: [Date] = []
        for offset in 0..<days {
            guard let day = calendar.date(byAdding: .day, value: offset, to: today), !excluded.contains(day) else { continue }
            let minute = Int.random(in: settings.windowStartMinute..<settings.windowEndMinute, using: &rng)
            let second = Int.random(in: 0..<60, using: &rng)
            guard let date = calendar.date(byAdding: .second, value: minute * 60 + second, to: day), date > now else { continue }
            result.append(date)
            if result.count == min(limit, maxPending) { break }
        }
        return result
    }

    public static func randomTimes(settings: SnapSettings, days: Int = 14, from now: Date = .now, calendar: Calendar = .current,
                                   excludingDays: Set<Date> = [], limit: Int = maxPending) -> [Date] {
        var rng = SystemRandomNumberGenerator()
        return randomTimes(settings: settings, days: days, from: now, calendar: calendar, excludingDays: excludingDays, limit: limit, using: &rng)
    }

    /// Stable prompt for a given day so the notification and the camera agree.
    public static func prompt(for date: Date, calendar: Calendar = .current) -> String {
        let day = calendar.ordinality(of: .day, in: .era, for: date) ?? 0
        return prompts[day % prompts.count]
    }
}
