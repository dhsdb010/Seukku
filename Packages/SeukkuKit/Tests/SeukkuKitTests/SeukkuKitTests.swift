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

@Suite struct CutoutGeometryTests {
    /// 4×3 label map, row 0 = top: label 1 is 2 px top-left, label 2 is 5 px bottom-right.
    let map: [UInt8] = [1, 1, 0, 0,
                        0, 0, 2, 2,
                        0, 2, 2, 2]

    @Test func statsCountAndBoundEveryLabel() {
        let s = CutoutGeometry.labelStats(bytes: map, width: 4, height: 3, bytesPerRow: 4)
        #expect(s[1]?.count == 2)
        #expect(s[2]?.count == 5)
        #expect(s[2].map { [$0.minX, $0.minY, $0.maxX, $0.maxY] } == [1, 1, 3, 2])
        #expect(s[0] == nil)
    }

    @Test func biggestSubjectWinsByDefault() {
        let s = CutoutGeometry.labelStats(bytes: map, width: 4, height: 3, bytesPerRow: 4)
        #expect(CutoutGeometry.largestLabel(s) == 2)
        #expect(CutoutGeometry.largestLabel([:]) == nil)
    }

    @Test func tapPicksTheLabelUnderTheFinger() {
        #expect(CutoutGeometry.label(atNormalized: CGPoint(x: 0.1, y: 0.1), bytes: map, width: 4, height: 3, bytesPerRow: 4) == 1)
        #expect(CutoutGeometry.label(atNormalized: CGPoint(x: 0.9, y: 0.9), bytes: map, width: 4, height: 3, bytesPerRow: 4) == 2)
        #expect(CutoutGeometry.label(atNormalized: CGPoint(x: 1.5, y: 0.5), bytes: map, width: 4, height: 3, bytesPerRow: 4) == 0)
    }

    @Test func coverageFindsBoundsAndMainMass() throws {
        // 10×10 map: a 4×4 block at (2,2)…(5,5) plus one stray pixel at (9,0).
        var bytes = [UInt8](repeating: 0, count: 100)
        for y in 2...5 { for x in 2...5 { bytes[y * 10 + x] = 255 } }
        bytes[9] = 255
        let c = try #require(CutoutGeometry.coverage(bytes: bytes, width: 10, height: 10, bytesPerRow: 10))
        #expect(abs(c.bounds.minX - 0.2) < 0.001 && abs(c.bounds.maxX - 1.0) < 0.001)
        #expect(c.centroid.x < 0.5)               // mass stays with the block, not the stray pixel
        #expect(CutoutGeometry.coverage(bytes: [UInt8](repeating: 0, count: 4), width: 2, height: 2, bytesPerRow: 2) == nil)
    }

    @Test func placementFitsTheBoxAndCentresTheMass() {
        let canvas: CGFloat = 280
        let r = CutoutGeometry.gridPlacement(contentSize: CGSize(width: 200, height: 100), centroid: CGPoint(x: 0.5, y: 0.5), canvas: canvas)
        #expect(abs(r.width - 220) < 0.001)       // longest side = 220 / 280 box
        #expect(abs(r.midX - 140) < 0.001 && abs(r.midY - 140) < 0.001)
        // Mass far to one side: shifted toward centre but never leaves the canvas.
        let s = CutoutGeometry.gridPlacement(contentSize: CGSize(width: 100, height: 100), centroid: CGPoint(x: 0.05, y: 0.5), canvas: canvas)
        #expect(s.minX >= 0 && s.maxX <= canvas)
    }

    @Test func outlineIsEightOver220AfterFitting() {
        let side: CGFloat = 1000
        let w = CutoutGeometry.outlineWidth(forSubjectSide: side)
        let scale = 220 / (side + 2 * w)          // fit subject + edge into the 220 box
        #expect(abs(w * scale - 8) < 0.001)
    }

    @Test func shapesStayInsideTheirRect() {
        let rect = CGRect(x: 10, y: 20, width: 200, height: 120)
        for style in StickerShapeStyle.allCases {
            let b = CutoutGeometry.shapePath(style, in: rect).boundingBoxOfPath
            #expect(rect.insetBy(dx: -0.5, dy: -0.5).contains(b), "\(style) spills outside")
        }
        #expect(CutoutGeometry.stickerRect(canvas: 280, aspect: 2) == CGRect(x: 30, y: 85, width: 220, height: 110))
    }
}
