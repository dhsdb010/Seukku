import Foundation

/// What the countdown is for. Drives template and word recommendations.
public enum CountdownCategory: String, Codable, CaseIterable, Sendable, Identifiable {
    case exam, work, event, holiday
    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .exam: "Exam"
        case .work: "Work"
        case .event: "Event"
        case .holiday: "Holiday"
        }
    }
}

public struct Countdown: Codable, Hashable, Sendable, Identifiable {
    public var id: UUID
    public var title: String
    public var targetDate: Date
    /// When the countdown was created; used for the progress ring.
    public var startDate: Date
    public var category: CountdownCategory

    public init(id: UUID = UUID(), title: String, targetDate: Date, startDate: Date = .now, category: CountdownCategory) {
        self.id = id
        self.title = title
        self.targetDate = targetDate
        self.startDate = startDate
        self.category = category
    }

    /// Whole calendar days from `now` to the target day (D-day style: target day itself is 0).
    public func daysLeft(from now: Date = .now, calendar: Calendar = .current) -> Int {
        let from = calendar.startOfDay(for: now)
        let to = calendar.startOfDay(for: targetDate)
        return calendar.dateComponents([.day], from: from, to: to).day ?? 0
    }

    /// "D-14", "D-Day", or "D+3" after the date passes.
    public func dLabel(from now: Date = .now, calendar: Calendar = .current) -> String {
        let d = daysLeft(from: now, calendar: calendar)
        if d == 0 { return "D-Day" }
        return d > 0 ? "D-\(d)" : "D+\(-d)"
    }

    /// Fraction of the time between `startDate` and `targetDate` that has passed, clamped to 0...1.
    public func progress(at now: Date = .now) -> Double {
        let total = targetDate.timeIntervalSince(startDate)
        guard total > 0 else { return 1 }
        return min(1, max(0, now.timeIntervalSince(startDate) / total))
    }
}
