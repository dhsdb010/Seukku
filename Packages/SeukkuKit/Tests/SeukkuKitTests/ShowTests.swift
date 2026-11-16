import Foundation
import Testing
@testable import SeukkuKit

@Suite struct ShowTests {
    let t0 = Date(timeIntervalSince1970: 1_800_000_000)

    @Test func captionIsTrimmedAndLimited() {
        let long = String(repeating: "a", count: 80)
        #expect(ShowPost(caption: "  exam week  ").caption == "exam week")
        #expect(ShowPost(caption: long).caption.count == ShowPost.captionLimit)
    }

    @Test func onePersonOneReaction() {
        var post = ShowPost(caption: "hi")
        post.react(from: "Mina", with: .heart)
        post.react(from: "Jun", with: .star)
        post.react(from: "Mina", with: .star)       // replaces Mina's heart
        #expect(post.reactions.count == 2)
        #expect(post.reaction(from: "Mina") == .star)
        post.react(from: "Mina", with: .star)       // same sticker again removes it
        #expect(post.reaction(from: "Mina") == nil)
        #expect(post.reactions.count == 1)
    }

    @Test func yourTurnUntilYouShowToday() {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Asia/Seoul")!
        let friend = ShowPost(author: "Mina", isMine: false, date: t0, caption: "")
        let yesterday = ShowPost(date: t0.addingTimeInterval(-86_400), caption: "")
        #expect(!ShowFeed.hasShownToday([friend, yesterday], now: t0, calendar: cal))
        #expect(ShowFeed.hasShownToday([friend, ShowPost(date: t0, caption: "")], now: t0, calendar: cal))
    }

    @Test func storeKeepsNewestFirst() throws {
        let store = SharedStore(rootURL: FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString))
        let old = ShowPost(date: t0, caption: "old"), new = ShowPost(date: t0.addingTimeInterval(60), caption: "new")
        try store.saveShows([old, new])
        #expect(store.loadShows().map(\.caption) == ["new", "old"])
    }
}
