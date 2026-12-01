import Foundation
import Testing
@testable import SeukkuKit

@Suite struct FocusRewardTests {
    let t0 = Date(timeIntervalSince1970: 1_000_000)
    let heart = FocusReward(shape: .heart, tint: "FF0099")

    @Test func developsInStages() {
        let s = FocusSession(startDate: t0, minutes: 40, reward: heart)
        #expect(FocusReward.stage(FocusReward.developed(s, at: t0)) == .blank)
        #expect(FocusReward.stage(FocusReward.developed(s, at: t0.addingTimeInterval(12 * 60))) == .outline)   // 30%
        #expect(FocusReward.stage(FocusReward.developed(s, at: t0.addingTimeInterval(30 * 60))) == .colour)    // 75%
        #expect(FocusReward.stage(FocusReward.developed(s, at: t0.addingTimeInterval(40 * 60))) == .holo)
        #expect(FocusReward.developed(s, at: t0.addingTimeInterval(90 * 60)) == 1)
    }

    @Test func aFinishedBlockGivesTheFullSticker() {
        let s = FocusSession(startDate: t0, minutes: 25, reward: heart)
        #expect(FocusReward.outcome(for: s, at: s.endDate, fullToday: 0) == .full(heart))
        let old = FocusSession(startDate: t0, minutes: 25)                // saved before rewards existed
        #expect(FocusReward.outcome(for: old, at: old.endDate, fullToday: 0) == .full(.default))
    }

    @Test func shortBlocksAndTheDailyCapGiveNothing() {
        let short = FocusSession(startDate: t0, minutes: 9, reward: heart)
        guard case .nothing = FocusReward.outcome(for: short, at: short.endDate, fullToday: 0) else { Issue.record("9 min gave a sticker"); return }
        let s = FocusSession(startDate: t0, minutes: 25, reward: heart)
        guard case .nothing = FocusReward.outcome(for: s, at: s.endDate, fullToday: FocusReward.dailyCap) else { Issue.record("cap ignored"); return }
    }

    @Test func endingEarlyKeepsAHalfDevelopedSticker() {
        var s = FocusSession(startDate: t0, minutes: 40, reward: heart)
        s.endedEarlyAt = t0.addingTimeInterval(20 * 60)
        #expect(FocusReward.outcome(for: s, at: t0.addingTimeInterval(21 * 60), fullToday: 0) == .unfinished(heart, developed: 0.5))

        var quick = FocusSession(startDate: t0, minutes: 40, reward: heart)
        quick.endedEarlyAt = t0.addingTimeInterval(4 * 60)                  // under 5 min: nothing
        guard case .nothing = FocusReward.outcome(for: quick, at: t0.addingTimeInterval(5 * 60), fullToday: 0) else { Issue.record("4 min gave a sticker"); return }
    }

    @Test func sessionsWithoutARewardStillDecode() throws {
        let s = FocusSession(startDate: t0, minutes: 25, reward: heart)
        var json = try JSONSerialization.jsonObject(with: JSONEncoder().encode(s)) as! [String: Any]
        json.removeValue(forKey: "reward")
        let back = try JSONDecoder().decode(FocusSession.self, from: JSONSerialization.data(withJSONObject: json))
        #expect(back.reward == nil && back.minutes == 25)
    }
}
