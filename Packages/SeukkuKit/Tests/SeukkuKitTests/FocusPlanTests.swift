import Foundation
import Testing
@testable import SeukkuKit

@Suite struct FocusPlanTests {
    var cal: Calendar = { var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "Asia/Seoul")!; return c }()
    func day(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 0, _ min: Int = 0) -> Date {
        cal.date(from: DateComponents(year: y, month: m, day: d, hour: h, minute: min))!
    }

    // MARK: Cutting a block short

    @Test func cuttingABlockShortIsNotFinishing() {
        let t0 = day(2026, 11, 16, 20)
        var s = FocusSession(startDate: t0, minutes: 25)
        s.setRemaining(minutes: 1, now: t0.addingTimeInterval(60))           // 1 min in, set to 1 min left
        #expect(s.committed == 25)
        let end = s.endDate
        #expect(FocusReward.developed(s, at: end) < 0.1)                      // 2 of 25 min
        guard case .nothing = FocusReward.outcome(for: s, at: end, fullToday: 0) else { Issue.record("a 2-minute block was rewarded"); return }
    }

    @Test func growingABlockRaisesTheCommitment() {
        let t0 = day(2026, 11, 16, 20)
        var s = FocusSession(startDate: t0, minutes: 25)
        s.setRemaining(minutes: 40, now: t0.addingTimeInterval(10 * 60))
        #expect(s.committed == 50)
        #expect(FocusReward.outcome(for: s, at: s.endDate, fullToday: 0) == .full(.default))
    }

    @Test func plannedBlocksCantBeShortened() {
        let t0 = day(2026, 11, 16, 19)
        let ref = FocusSession.PlannedRef(planID: UUID(), sessionID: "x", minutes: 60)
        var s = FocusSession(startDate: t0, minutes: 10, planned: ref)          // asks for less than the plan
        #expect(s.minutes == 60)
        s.setRemaining(minutes: 1, now: t0.addingTimeInterval(5 * 60))
        #expect(s.endDate == t0.addingTimeInterval(3600))                       // still the plan's hour
        #expect(s.minimumRemainingMinutes(at: t0.addingTimeInterval(5 * 60)) == 55)
        s.setRemaining(minutes: 70, now: t0.addingTimeInterval(5 * 60))        // longer is fine
        #expect(s.minutes == 75)
    }

    // MARK: Plans

    @Test func twoWeeksOfOneHourEveryDay() {
        let now = day(2026, 11, 16, 10)
        let goal = FocusGoal(title: "Final exam", horizon: .dDay, deadline: day(2026, 11, 30), packID: "")
        let plan = FocusPlan.suggested(for: goal, from: now, calendar: cal)
        let sessions = plan.sessions(calendar: cal)
        #expect(sessions.count == 13)                                           // Nov 17 … Nov 29
        #expect(sessions.first?.start == day(2026, 11, 17, 19))
        #expect(sessions.allSatisfy { $0.minutes == 60 })
        #expect(plan.summary(calendar: cal).hasPrefix("Every day · 1 h at"))
        // 13 blocks: the biggest focus pack it can complete is the 12-sticker one.
        #expect(PackProgress.suggestedPack(for: sessions.count, in: ShopCatalog.focusPacks)?.stickers.count == 12)
    }

    @Test func weekdaysAndSeveralBlocksADay() {
        let plan = FocusPlan(goalID: UUID(), minutesPerSession: 50, sessionsPerDay: 2, weekdays: FocusPlan.weekdaysOnly,
                             startMinute: 18 * 60, startDay: day(2026, 11, 16), endDay: day(2026, 11, 23))
        let s = plan.sessions(calendar: cal)
        #expect(s.count == 10)                                                  // Mon–Fri × 2
        #expect(s[1].start == day(2026, 11, 16, 19))                            // 18:00 + 50 + 10 min break
        #expect(Set(s.map(\.id)).count == s.count)
    }

    @Test func aDeadlineHourBecomesBackToBackBlocks() {
        let now = day(2026, 11, 16, 14)
        let goal = FocusGoal(title: "Essay", horizon: .tHour, deadline: day(2026, 11, 16, 16), packID: "")
        let s = FocusPlan.suggested(for: goal, from: now, calendar: cal).sessions(calendar: cal)
        #expect(s.count == 3)                                                   // 25 + 10 + 25 + 10 + 25 fits in 115 min
        #expect(s.allSatisfy { $0.end <= goal.deadline })
        #expect(FocusPlan.suggested(for: goal, from: now, calendar: cal).summary(calendar: cal).hasPrefix("Today · 3 × 25 min from"))
    }

    // MARK: Parts

    @Test func aStickerNeedsThePlannedBlockRunInFull() {
        let plan = FocusPlan(goalID: UUID(), minutesPerSession: 60, weekdays: FocusPlan.everyDay,
                             startMinute: 19 * 60, startDay: day(2026, 11, 17), endDay: day(2026, 11, 20))
        let first = plan.sessions(calendar: cal)[0]
        let ref = FocusSession.PlannedRef(planID: plan.id, sessionID: first.id, minutes: 60)

        let onTime = FocusSession(startDate: first.start.addingTimeInterval(5 * 60), minutes: 60, planned: ref)
        #expect(PackProgress.earnsSticker(onTime, for: first, at: onTime.endDate))
        #expect(!PackProgress.earnsSticker(onTime, for: first, at: onTime.endDate.addingTimeInterval(-60)))   // not done yet

        var stopped = onTime
        stopped.endedEarlyAt = onTime.startDate.addingTimeInterval(30 * 60)
        #expect(!PackProgress.earnsSticker(stopped, for: first, at: onTime.endDate))

        let muchLater = FocusSession(startDate: first.start.addingTimeInterval(3 * 3600), minutes: 60, planned: ref)
        #expect(!PackProgress.earnsSticker(muchLater, for: first, at: muchLater.endDate))

        let free = FocusSession(startDate: first.start, minutes: 60)          // not started from the plan
        #expect(!PackProgress.earnsSticker(free, for: first, at: free.endDate))
    }

    @Test func collectingAPack() {
        var pack = PackProgress(packID: "p", size: 3)
        #expect(pack.next.index == 0)
        let first = pack.add("a"), again = pack.add("a")
        #expect(first?.index == 0 && first?.holo == false)
        #expect(again == nil)                                                    // once per block
        pack.add("b"); pack.add("c")
        #expect(pack.isComplete && pack.collected == 3)
        let extra = pack.add("d")                                               // after the pack: holo copies
        #expect(extra?.index == 0 && extra?.holo == true)
    }

    @Test func suggestedPacksFitThePlan() {
        let packs = ShopCatalog.focusPacks
        #expect(PackProgress.suggestedPack(for: 8, in: packs)?.stickers.count == 8)
        #expect(PackProgress.suggestedPack(for: 7, in: packs)?.stickers.count == 6)
        #expect(PackProgress.suggestedPack(for: 2, in: packs)?.stickers.count == 3)   // smallest when none fits
        #expect(packs.allSatisfy { ShopCatalog.sample.artist($0.artistID) != nil && $0.price.isFree })
    }

    @Test func theDeadlineDecidesTheKindOfPlan() {
        let now = day(2026, 11, 24, 14)
        #expect(GoalHorizon.inferred(deadline: day(2026, 11, 24, 17), now: now, calendar: cal) == .tHour)   // 3 h away
        #expect(GoalHorizon.inferred(deadline: day(2026, 11, 24, 23, 59), now: now, calendar: cal) == .day)
        #expect(GoalHorizon.inferred(deadline: day(2026, 11, 30, 21), now: now, calendar: cal) == .dDay)
        #expect(GoalHorizon.inferred(deadline: day(2027, 1, 13, 21), now: now, calendar: cal) == .month)
        #expect(GoalHorizon.inferred(deadline: day(2027, 6, 1), now: now, calendar: cal) == .year)
    }
}
