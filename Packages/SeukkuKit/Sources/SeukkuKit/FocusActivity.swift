#if canImport(ActivityKit)
import ActivityKit
import Foundation

/// Focus timer Live Activity: Lock Screen banner, Dynamic Island, and (when charging on its side) StandBy.
/// iOS ticks the time itself (`Text(timerInterval:)`), so the app sends no updates while it runs.
public struct FocusActivityAttributes: ActivityAttributes {
    public struct ContentState: Codable, Hashable, Sendable {
        public var startDate: Date
        public var endDate: Date
        /// True after "End focus early": the banner stops counting and shows how long it ran.
        public var endedEarly: Bool

        public init(startDate: Date, endDate: Date, endedEarly: Bool = false) {
            self.startDate = startDate
            self.endDate = endDate
            self.endedEarly = endedEarly
        }
    }

    public var sessionID: UUID
    public var minutes: Int

    public init(sessionID: UUID, minutes: Int) {
        self.sessionID = sessionID
        self.minutes = minutes
    }
}
#endif
