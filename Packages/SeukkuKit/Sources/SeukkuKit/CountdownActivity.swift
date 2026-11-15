#if canImport(ActivityKit)
import ActivityKit
import Foundation

/// Lock Screen Live Activity: a full-color countdown banner (~160 pt max) with the sticker of the day.
/// Started from the app or from a widget button via `StartCountdownActivityIntent` (no server needed).
public struct CountdownActivityAttributes: ActivityAttributes {
    public struct ContentState: Codable, Hashable, Sendable {
        public var targetDate: Date
        public var startDate: Date
        /// Starter sticker shown on the left; collected PNGs come later (4 KB payload limit → pass an ID, not the image).
        public var sticker: StarterSticker

        public init(targetDate: Date, startDate: Date, sticker: StarterSticker) {
            self.targetDate = targetDate
            self.startDate = startDate
            self.sticker = sticker
        }
    }

    public var title: String

    public init(title: String) { self.title = title }
}
#endif
