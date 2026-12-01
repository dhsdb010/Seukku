import Foundation
import Testing
@testable import SeukkuKit

@Suite struct SwapTests {
    @Test func touchNeedsSteadyCloseReadings() {
        var d = TouchDetector(threshold: 0.12, needed: 3)
        let readings: [Float?] = [0.5, 0.10, 0.11, 0.30, 0.08, nil, 0.05, 0.06, 0.07, 0.05]
        let fired = readings.map { d.update(distance: $0) }
        // Swinging away or losing the reading starts over; it fires on the third close reading, once.
        #expect(fired == [false, false, false, false, false, false, false, false, true, false])
        d.reset()
        #expect(!d.fired)
    }

    @Test func onlyOnePhoneInvites() {
        #expect(SwapRole.shouldInvite(myID: "A", peerID: "B") != SwapRole.shouldInvite(myID: "B", peerID: "A"))
    }

    @Test func messagesRoundTrip() throws {
        let gift = StickerGift(title: "Blue mug", from: "Mina", madeOn: Date(timeIntervalSince1970: 1_800_000_000),
                               imagePNG: Data([1, 2, 3]), starter: .mug, tint: "snapBlue")
        guard case .gift(let back) = try SwapMessage.decode(SwapMessage.gift(gift).encoded()) else {
            Issue.record("wrong case"); return
        }
        #expect(back == gift)
        guard case .token(let token) = try SwapMessage.decode(SwapMessage.token(Data([9])).encoded()) else {
            Issue.record("wrong case"); return
        }
        #expect(token == Data([9]))
    }
}
