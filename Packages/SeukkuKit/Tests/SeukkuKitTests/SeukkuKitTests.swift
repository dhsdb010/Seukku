import Foundation
import CoreGraphics
import Testing
@testable import SeukkuKit

/// Deterministic RNG so the snap-time tests are repeatable.
struct SeededRNG: RandomNumberGenerator {
    var state: UInt64
    mutating func next() -> UInt64 {
        state = state &* 6364136223846793005 &+ 1442695040888963407
        return state
    }
}

@Suite struct CountdownTests {
    let cal: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Asia/Seoul")!
        return c
    }()

    func date(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 9) -> Date {
        cal.date(from: DateComponents(year: y, month: m, day: d, hour: h))!
    }

    @Test func daysLeftCountsCalendarDays() {
        let c = Countdown(title: "Final", targetDate: date(2026, 11, 28, 9), category: .exam)
        #expect(c.daysLeft(from: date(2026, 11, 14, 23), calendar: cal) == 14)
        #expect(c.dLabel(from: date(2026, 11, 14), calendar: cal) == "D-14")
        #expect(c.dLabel(from: date(2026, 11, 28, 22), calendar: cal) == "D-Day")
        #expect(c.dLabel(from: date(2026, 11, 30), calendar: cal) == "D+2")
    }

    @Test func daysLeftCrossesMonthAndYear() {
        let c = Countdown(title: "Beta", targetDate: date(2027, 1, 31), category: .work)
        #expect(c.daysLeft(from: date(2026, 11, 14), calendar: cal) == 78)
    }

    @Test func progressIsClamped() {
        let c = Countdown(title: "x", targetDate: date(2026, 11, 28), startDate: date(2026, 11, 18), category: .exam)
        #expect(c.progress(at: date(2026, 11, 10)) == 0)
        #expect(abs(c.progress(at: date(2026, 11, 23)) - 0.5) < 0.0001)
        #expect(c.progress(at: date(2026, 12, 1)) == 1)
    }
}

@Suite struct SnapSchedulerTests {
    let cal: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Asia/Seoul")!
        return c
    }()

    @Test func timesStayInsideWindowAndInFuture() {
        var rng = SeededRNG(state: 42)
        let now = cal.date(from: DateComponents(year: 2026, month: 11, day: 14, hour: 15))!
        let settings = SnapSettings(windowStartMinute: 13 * 60, windowEndMinute: 18 * 60)
        let times = SnapScheduler.randomTimes(settings: settings, days: 30, from: now, calendar: cal, using: &rng)
        #expect(times.count >= 29 && times.count <= 30)
        for t in times {
            #expect(t > now)
            let comps = cal.dateComponents([.hour, .minute], from: t)
            let minute = comps.hour! * 60 + comps.minute!
            #expect(minute >= 13 * 60 && minute < 18 * 60)
        }
        // one per day
        #expect(Set(times.map { cal.startOfDay(for: $0) }).count == times.count)
    }

    @Test func neverExceedsPendingLimit() {
        var rng = SeededRNG(state: 7)
        let now = cal.date(from: DateComponents(year: 2026, month: 11, day: 14, hour: 0))!
        let times = SnapScheduler.randomTimes(settings: .default, days: 200, from: now, calendar: cal, using: &rng)
        #expect(times.count == SnapScheduler.maxPending)
        #expect(SnapScheduler.maxPending <= 64)
    }

    @Test func coveredDaysAreSkippedAndLimitIsRespected() {
        var rng = SeededRNG(state: 3)
        let now = cal.date(from: DateComponents(year: 2026, month: 11, day: 14, hour: 9))!
        let today = cal.startOfDay(for: now)
        let tomorrow = cal.date(byAdding: .day, value: 1, to: today)!
        // A snap already fired today at 1:30 PM and one is pending tomorrow → neither day gets another.
        let covered: Set<Date> = [cal.date(byAdding: .minute, value: 13 * 60 + 30, to: today)!, tomorrow]
        let times = SnapScheduler.randomTimes(settings: .default, days: 5, from: now, calendar: cal, excludingDays: covered, using: &rng)
        let days = Set(times.map { cal.startOfDay(for: $0) })
        #expect(!days.contains(today) && !days.contains(tomorrow))
        #expect(times.count == 3)

        var rng2 = SeededRNG(state: 4)
        #expect(SnapScheduler.randomTimes(settings: .default, days: 30, from: now, calendar: cal, limit: 2, using: &rng2).count == 2)
    }

    @Test func disabledOrEmptyWindowSchedulesNothing() {
        var rng = SeededRNG(state: 1)
        #expect(SnapScheduler.randomTimes(settings: SnapSettings(isEnabled: false), using: &rng).isEmpty)
        #expect(SnapScheduler.randomTimes(settings: SnapSettings(windowStartMinute: 600, windowEndMinute: 600), using: &rng).isEmpty)
    }
}

@Suite struct CanvasTests {
    @Test func boardRoundTripsThroughJSON() throws {
        let board = Board(name: "Exam week", templateID: "exam-countdown", layers: [
            CanvasLayer(kind: .starter(.star, tint: "butter"), center: CGPoint(x: 0.8, y: 0.4), width: 0.2, rotationDegrees: -10),
            CanvasLayer(kind: .word("one page at a time ✿"), center: CGPoint(x: 0.3, y: 0.7), width: 0.5),
            CanvasLayer(kind: .photo(assetName: nil, caption: "study buddy ♡"), center: CGPoint(x: 0.27, y: 0.48), width: 0.37),
            CanvasLayer(kind: .collected(stickerID: UUID()), center: CGPoint(x: 0.73, y: 0.57), width: 0.27),
        ])
        let store = SharedStore(rootURL: FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString))
        try store.write(board, to: store.boardURL)
        #expect(store.read(Board.self, from: store.boardURL) == board)
    }

    @Test func bringToFrontMovesLayerLast() {
        let a = CanvasLayer(kind: .tape(tint: "mint"), center: .zero, width: 0.1)
        let b = CanvasLayer(kind: .word("hi"), center: .zero, width: 0.1)
        var board = Board(name: "b", templateID: "t", layers: [a, b])
        board.bringToFront(a.id)
        #expect(board.layers.map(\.id) == [b.id, a.id])
    }
}

@Suite struct SafeZoneTests {
    @Test func stickerOnClockIsFlagged() {
        let onClock = CGRect(x: 0.4, y: 0.1, width: 0.2, height: 0.08)
        #expect(SafeZones.overlaps(onClock).contains(.clock))
    }

    @Test func stickerInFreeAreaIsClear() {
        let free = CGRect(x: 0.6, y: 0.5, width: 0.25, height: 0.12)
        #expect(SafeZones.overlaps(free).isEmpty)
    }

    @Test func nudgeMovesBelowWidgets() {
        let onClock = CGRect(x: 0.4, y: 0.1, width: 0.2, height: 0.08)
        let c = SafeZones.nudgedOutOfClock(onClock)
        let moved = CGRect(x: c.x - 0.1, y: c.y - 0.04, width: 0.2, height: 0.08)
        #expect(!SafeZones.overlaps(moved, threshold: 0).contains(.clock))
        #expect(!SafeZones.overlaps(moved, threshold: 0).contains(.widgets))
    }
}

@Suite struct SharedStoreTests {
    @Test func toggleTodoFlipsOnlyThatItem() throws {
        let store = SharedStore(rootURL: FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString))
        try store.saveSnapshot(.placeholder)
        let after = try store.toggleTodo(id: "review-5")
        #expect(after.todos.first { $0.id == "review-5" }?.isDone == true)
        #expect(after.todos.first { $0.id == "flashcards" }?.isDone == true)
        #expect(store.loadSnapshot().todos == after.todos)
    }

    @Test func recommendationsPutCategoryFirst() {
        #expect(Recommendations.templates(for: .exam).first?.id == "exam-countdown")
        #expect(Recommendations.words(for: .exam, daysLeft: 14).contains("D-14, let's go!"))
    }
}
