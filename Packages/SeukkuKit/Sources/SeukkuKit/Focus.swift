import Foundation

/// Which face the focus timer uses (design/FOCUS_TIMER.md): A disc, B square clock, C segment.
public enum FocusStyle: String, Codable, CaseIterable, Sendable {
    case disc, square, segment, ruler

    public var displayName: String {
        switch self {
        case .disc: "Disc"
        case .square: "Clock"
        case .segment: "Segment"
        case .ruler: "Ruler"
        }
    }

    /// The face the user picked last. Kept in the App Group so the Lock Screen widget starts the same face.
    public static let defaultsKey = "focusStyle"
    public static var preferred: FocusStyle {
        UserDefaults(suiteName: SharedStore.appGroupID)?.string(forKey: defaultsKey).flatMap(FocusStyle.init(rawValue:)) ?? .ruler
    }
}

/// One focus block. Written to the App Group so the app, the widget button and the
/// Live Activity all agree on the same session.
public struct FocusSession: Codable, Hashable, Sendable, Identifiable {
    public var id: UUID
    public var startDate: Date
    public var endDate: Date
    public var style: FocusStyle
    /// Set when the session ends early. A session that runs to its end leaves this nil.
    public var endedEarlyAt: Date?
    /// True once the focus stamp has been added to the Sticker Book (it's only ever given once).
    public var isRewarded: Bool
    /// The sticker this block develops (nil in sessions saved before rewards, which use the default).
    public var reward: FocusReward?
    /// The longest the block was ever set to. Shortening the time left never lowers it, so cutting a block
    /// to 1 minute counts as ending early, not as finishing (nil in older sessions: use `minutes`).
    public var committedMinutes: Int?
    /// Set when the block is one from a focus plan. Its time can't be shortened below the plan.
    public var planned: PlannedRef?

    /// Which planned session a block is, and how long the plan asks for.
    public struct PlannedRef: Codable, Hashable, Sendable {
        public var planID: UUID
        public var sessionID: String
        public var minutes: Int
        public init(planID: UUID, sessionID: String, minutes: Int) {
            self.planID = planID; self.sessionID = sessionID; self.minutes = minutes
        }
    }

    public init(id: UUID = UUID(), startDate: Date = .now, minutes: Int, style: FocusStyle = .disc,
                reward: FocusReward? = nil, planned: PlannedRef? = nil) {
        let m = FocusDial.clampSession(max(minutes, planned?.minutes ?? 0))
        self.id = id
        self.startDate = startDate
        self.endDate = startDate.addingTimeInterval(TimeInterval(m * 60))
        self.style = style
        self.endedEarlyAt = nil
        self.isRewarded = false
        self.reward = reward
        self.committedMinutes = m
        self.planned = planned
    }

    /// What the block asked of you: the longest it was set to (see `committedMinutes`).
    public var committed: Int { max(committedMinutes ?? minutes, planned?.minutes ?? 0) }

    public var minutes: Int { Int((endDate.timeIntervalSince(startDate) / 60).rounded()) }

    /// Whole minutes still on the dial (rounded up, so 18:42 reads as 19 on the knob).
    public func remainingMinutes(at now: Date = .now) -> Int { Int((remaining(at: now) / 60).rounded(.up)) }

    /// Changing the time left while it runs: the block now ends `minutes` from now (1–120).
    /// A planned block can't end before the plan's time; any block that grows raises its commitment.
    public mutating func setRemaining(minutes: Int, now: Date = .now) {
        var end = now.addingTimeInterval(TimeInterval(FocusDial.clampSession(minutes) * 60))
        if let p = planned { end = max(end, startDate.addingTimeInterval(TimeInterval(p.minutes * 60))) }
        endDate = end
        committedMinutes = max(committed, self.minutes)
    }

    /// The fewest minutes the time left can be set to now (planned blocks can't be cut short).
    public func minimumRemainingMinutes(at now: Date = .now) -> Int {
        guard let p = planned else { return FocusDial.range.lowerBound }
        let left = startDate.addingTimeInterval(TimeInterval(p.minutes * 60)).timeIntervalSince(now)
        return max(FocusDial.range.lowerBound, Int((left / 60).rounded(.up)))
    }

    /// Seconds actually spent focusing so far (up to the end, or until it was ended early).
    public func spent(at now: Date = .now) -> TimeInterval {
        let end = min(now, endedEarlyAt ?? endDate)
        return max(0, end.timeIntervalSince(startDate))
    }

    public func remaining(at now: Date = .now) -> TimeInterval {
        if endedEarlyAt != nil { return 0 }
        return max(0, endDate.timeIntervalSince(now))
    }

    /// Minutes still on the dial, as a fraction of a full turn (60 min). Drives the red disc.
    public func dialFraction(at now: Date = .now) -> Double { remaining(at: now) / 3600 }

    public func isRunning(at now: Date = .now) -> Bool { endedEarlyAt == nil && now < endDate }
    public func isComplete(at now: Date = .now) -> Bool { endedEarlyAt == nil && now >= endDate }

    /// "18:42"
    public static func clockText(_ interval: TimeInterval) -> String {
        let s = Int(interval.rounded(.up))
        return String(format: "%d:%02d", s / 60, s % 60)
    }
}

/// Knob maths for the disc dial: one full turn = 60 minutes, 1-minute steps (rulebook §11.1).
public enum FocusDial {
    public static let range = 1...60
    public static let presets = [15, 25, 45, 60]

    public static func clamp(_ minutes: Int) -> Int { min(range.upperBound, max(range.lowerBound, minutes)) }

    /// A block can be longer than one knob turn: C2's HOUR +1 button goes up to 2 hours.
    public static let sessionRange = 1...120
    public static func clampSession(_ minutes: Int) -> Int { min(sessionRange.upperBound, max(sessionRange.lowerBound, minutes)) }

    /// Clockwise angle from 12 o'clock, in degrees (0..<360), for a point relative to the dial centre.
    public static func angle(dx: Double, dy: Double) -> Double {
        let deg = atan2(dx, -dy) * 180 / .pi
        return deg < 0 ? deg + 360 : deg
    }

    /// Minutes for a drag angle. `previous` stops the value wrapping past 60 → 0 or 1 → 60:
    /// the knob has a hard stop at both ends, it doesn't spin round.
    public static func minutes(forAngle angle: Double, previous: Int) -> Int {
        var m = Int((angle / 6).rounded())
        if m == 0 { m = 60 }
        if previous >= 45 && m <= 15 { return range.upperBound }
        if previous <= 15 && m >= 45 { return range.lowerBound }
        return clamp(m)
    }

    /// Sample C's knob turns 270°: 0 at 7:30 (−135° from 12), 30 at 12, 60 at 4:30 (+135°).
    public static let sweep: Double = 270

    /// Minutes for a drag angle on the 270° knob. The gap at the bottom keeps the nearest end,
    /// so the knob never jumps from 60 to 0 across it.
    public static func minutes(forSweepAngle angle: Double, previous: Int) -> Int {
        let a = angle > 180 ? angle - 360 : angle            // −180…180, 0 = 12 o'clock
        let half = sweep / 2
        if a > half || a < -half { return previous >= 30 ? range.upperBound : range.lowerBound }
        return clamp(Int(((a + half) / sweep * 60).rounded()))
    }

    /// Where the knob's dot points for a minute value, in degrees clockwise from 12 (−135…135).
    public static func sweepAngle(forMinutes minutes: Int) -> Double {
        Double(clamp(minutes)) / 60 * sweep - sweep / 2
    }

    /// The haptic a minute change should give: a firmer tick every 5 minutes, a rigid stop at the ends.
    /// Sample D's ruler: dragging left moves later minutes under the pointer. `pointsPerMinute` is the tick spacing.
    public static func minutes(rulerStart start: Int, dragX dx: Double, pointsPerMinute: Double) -> Int {
        clamp(Int((Double(start) - dx / pointsPerMinute).rounded()))
    }

    /// B's seconds hand as a fraction of a turn: seconds passed in the current minute, in whole seconds
    /// (so it lands on a tick and turns clockwise while the time left counts down).
    public static func secondsHandFraction(remaining: TimeInterval) -> Double {
        let left = Int(remaining.rounded(.up))
        return Double((60 - left % 60) % 60) / 60
    }

    public enum Tick: Equatable, Sendable { case none, minute, fiveMinute, endStop }

    public static func tick(from old: Int, to new: Int) -> Tick {
        guard old != new else { return .none }
        if new == range.lowerBound || new == range.upperBound { return .endStop }
        return new % 5 == 0 ? .fiveMinute : .minute
    }
}

public extension SharedStore {
    var focusURL: URL { rootURL.appendingPathComponent("focus-session.json") }
    func loadFocus() -> FocusSession? { read(FocusSession.self, from: focusURL) }
    func saveFocus(_ session: FocusSession) throws { try write(session, to: focusURL) }
}

/// Text for the 4-digit segment display: "MM:SS" under 100 minutes, otherwise "HH:MM".
public enum SegmentClock {
    public enum Unit: String, Sendable { case minSec = "MIN : SEC", hourMin = "HR : MIN" }

    public static func text(seconds interval: TimeInterval) -> (text: String, unit: Unit) {
        let s = max(0, Int(interval.rounded(.up)))
        if s < 100 * 60 { return (String(format: "%02d:%02d", s / 60, s % 60), .minSec) }
        let m = (s + 59) / 60
        return (String(format: "%02d:%02d", m / 60, m % 60), .hourMin)
    }

    /// The set screen shows whole minutes.
    public static func text(minutes: Int) -> (text: String, unit: Unit) { text(seconds: TimeInterval(minutes * 60)) }
}
