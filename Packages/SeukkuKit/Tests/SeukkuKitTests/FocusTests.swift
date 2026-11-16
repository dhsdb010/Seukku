import Foundation
import Testing
@testable import SeukkuKit

@Suite struct FocusTests {
    let t0 = Date(timeIntervalSince1970: 1_800_000_000)

    @Test func sessionCountsDownAndCompletes() {
        let s = FocusSession(startDate: t0, minutes: 25)
        #expect(s.minutes == 25)
        #expect(s.remaining(at: t0.addingTimeInterval(378)) == 25 * 60 - 378)
        #expect(FocusSession.clockText(s.remaining(at: t0.addingTimeInterval(378))) == "18:42")
        #expect(s.isRunning(at: t0.addingTimeInterval(60)))
        #expect(s.isComplete(at: t0.addingTimeInterval(25 * 60)))
        #expect(abs(s.dialFraction(at: t0) - 25.0 / 60) < 0.0001)
    }

    @Test func endingEarlyIsNotComplete() {
        var s = FocusSession(startDate: t0, minutes: 25)
        s.endedEarlyAt = t0.addingTimeInterval(12 * 60)
        #expect(!s.isRunning(at: t0.addingTimeInterval(13 * 60)))
        #expect(!s.isComplete(at: t0.addingTimeInterval(30 * 60)))
        #expect(s.remaining(at: t0) == 0)
    }

    @Test func knobChangesTheTimeLeftWhileRunning() {
        var s = FocusSession(startDate: t0, minutes: 25)
        let now = t0.addingTimeInterval(378)            // 18:42 left
        #expect(s.remainingMinutes(at: now) == 19)
        s.setRemaining(minutes: 30, now: now)
        #expect(s.remaining(at: now) == 30 * 60)
        #expect(s.isRunning(at: now))
        s.setRemaining(minutes: 90, now: now)           // clamped to the 60 end stop
        #expect(s.remaining(at: now) == 60 * 60)
    }

    @Test func minutesAreClamped() {
        #expect(FocusSession(startDate: t0, minutes: 0).minutes == 1)
        #expect(FocusSession(startDate: t0, minutes: 90).minutes == 60)
    }

    @Test func angleIsClockwiseFromTwelve() {
        #expect(abs(FocusDial.angle(dx: 0, dy: -1) - 0) < 0.001)
        #expect(abs(FocusDial.angle(dx: 1, dy: 0) - 90) < 0.001)
        #expect(abs(FocusDial.angle(dx: 0, dy: 1) - 180) < 0.001)
        #expect(abs(FocusDial.angle(dx: -1, dy: 0) - 270) < 0.001)
    }

    @Test func dialStopsAtTheEnds() {
        #expect(FocusDial.minutes(forAngle: 150, previous: 20) == 25)
        // Turning past 60 doesn't wrap to 0, and turning back past 1 doesn't jump to 60.
        #expect(FocusDial.minutes(forAngle: 4, previous: 58) == 60)
        #expect(FocusDial.minutes(forAngle: 350, previous: 3) == 1)
        #expect(FocusDial.minutes(forAngle: 0, previous: 2) == 1)
    }

    @Test func sweepKnobCovers270Degrees() {
        #expect(FocusDial.minutes(forSweepAngle: 0, previous: 20) == 30)            // 12 o'clock
        #expect(FocusDial.minutes(forSweepAngle: 360 - 135, previous: 5) == 1)      // 0 end, clamped to 1
        #expect(FocusDial.minutes(forSweepAngle: 135, previous: 50) == 60)
        #expect(FocusDial.minutes(forSweepAngle: 45, previous: 30) == 40)
        // The dead gap at the bottom holds the nearest end.
        #expect(FocusDial.minutes(forSweepAngle: 180, previous: 58) == 60)
        #expect(FocusDial.minutes(forSweepAngle: 180, previous: 3) == 1)
        #expect(FocusDial.sweepAngle(forMinutes: 30) == 0)
        #expect(FocusDial.sweepAngle(forMinutes: 60) == 135)
    }

    @Test func hapticTicks() {
        #expect(FocusDial.tick(from: 24, to: 24) == .none)
        #expect(FocusDial.tick(from: 23, to: 24) == .minute)
        #expect(FocusDial.tick(from: 24, to: 25) == .fiveMinute)
        #expect(FocusDial.tick(from: 59, to: 60) == .endStop)
        #expect(FocusDial.tick(from: 2, to: 1) == .endStop)
    }

    @Test func sessionRoundTripsThroughTheStore() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let store = SharedStore(rootURL: dir)
        let s = FocusSession(startDate: t0, minutes: 45)
        try store.saveFocus(s)
        #expect(store.loadFocus() == s)
    }
}
