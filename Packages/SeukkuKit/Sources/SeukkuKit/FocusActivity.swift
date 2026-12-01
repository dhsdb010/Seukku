#if canImport(ActivityKit)
import ActivityKit
import Foundation

/// Focus timer Live Activity: Lock Screen banner, Dynamic Island, and (when charging on its side) StandBy.
/// Design: Figma "v0.9 · Live Activities". iOS ticks the time, ring and ruler itself (`timerInterval`),
/// so the app sends no updates while it runs. When the end time passes the activity goes stale and the
/// banner shows "Done" by itself, even with the app closed.
public struct FocusActivityAttributes: ActivityAttributes {
    public struct ContentState: Codable, Hashable, Sendable {
        public var startDate: Date
        /// When the block ends; after "End focus early" it is the time it was stopped.
        public var endDate: Date
        /// True after "End focus early": the banner stops counting and shows how long it ran.
        public var endedEarly: Bool
        /// True in the final content sent once the block ran out.
        public var finished: Bool
        /// How far the reward sticker developed when the block was stopped (0…1).
        public var developed: Double?

        public init(startDate: Date, endDate: Date, endedEarly: Bool = false, finished: Bool = false, developed: Double? = nil) {
            self.startDate = startDate
            self.endDate = endDate
            self.endedEarly = endedEarly
            self.finished = finished
            self.developed = developed
        }
    }

    public var sessionID: UUID
    public var minutes: Int
    /// The sticker developing during this block.
    public var reward: FocusReward?
    /// For a planned block, the pack sticker it earns: "Sticker 5 of 12".
    public var badge: String?

    public init(sessionID: UUID, minutes: Int, reward: FocusReward? = nil, badge: String? = nil) {
        self.sessionID = sessionID
        self.minutes = minutes
        self.reward = reward
        self.badge = badge
    }
}
#endif
