import Foundation
import Testing
@testable import SeukkuKit

@Suite struct FriendsTests {
    @Test func inviteLinkRoundTrips() throws {
        let card = FriendCard(code: "k7q2md", name: "  미나 Mina ✿ ")
        let url = InviteLink.url(for: card)
        #expect(url.scheme == "seukku" && url.host == "invite")
        let back = try #require(InviteLink.card(from: url))
        #expect(back == FriendCard(code: "K7Q2MD", name: "미나 Mina ✿"))
        #expect(InviteLink.message(for: card).contains(url.absoluteString))
    }

    @Test func badLinksAreRejected() {
        #expect(InviteLink.card(from: URL(string: "seukku://invite?c=ABC")!) == nil)            // too short
        #expect(InviteLink.card(from: URL(string: "seukku://invite?c=AB0O1I")!) == nil)         // look-alikes
        #expect(InviteLink.card(from: URL(string: "seukku://studio?c=K7Q2MD")!) == nil)         // not an invite
        #expect(InviteLink.card(from: URL(string: "https://seukku.app/i?c=K7Q2MD&n=Jun")!)?.name == "Jun")
        #expect(InviteLink.card(from: URL(string: "seukku://invite?c=K7Q2MD")!)?.name == "A friend")
    }

    @Test func newCodesAreValid() {
        for _ in 0..<50 { #expect(FriendCard.isValidCode(FriendCard.newCode())) }
    }

    @Test func listRules() {
        var list = FriendList()
        let mina = FriendCard(code: "MINA22", name: "Mina")
        #expect(list.add(mina, myCode: "MEME22", via: .link) == .added)
        #expect(list.add(mina, myCode: "MEME22", via: .nearby) == .alreadyFriends)
        #expect(list.add(FriendCard(code: "MINA22", name: "Mina ✿"), myCode: "MEME22", via: .link) == .updatedName)
        #expect(list.friends.first?.name == "Mina ✿")
        #expect(list.add(FriendCard(code: "MEME22", name: "Me"), myCode: "meme22", via: .link) == .isYou)
        list.block("MINA22")
        #expect(list.friends.isEmpty)
        #expect(list.add(mina, myCode: "MEME22", via: .link) == .blocked)
    }

    @Test func listIsCappedAt20() {
        var list = FriendList()
        for i in 0..<FriendList.limit {
            let code = String(Array(FriendCard.alphabet)[i]) + "AAAAA"
            #expect(list.add(FriendCard(code: code, name: "F\(i)"), myCode: "MEME22", via: .link) == .added)
        }
        #expect(list.add(FriendCard(code: "ZZZZZZ", name: "one more"), myCode: "MEME22", via: .link) == .full)
    }

    @Test func rewardsProgress() {
        #expect(InviteRewards.next(friends: 2)! == (2, 3, "a holo pack"))
        #expect(InviteRewards.next(friends: 3)! == (3, 10, "a year of Seukku+"))
        #expect(InviteRewards.next(friends: 10) == nil)
    }

    @Test func listRoundTripsThroughTheStore() throws {
        let store = SharedStore(rootURL: FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString))
        var list = FriendList()
        list.add(FriendCard(code: "MINA22", name: "Mina"), myCode: "MEME22", via: .nearby, now: Date(timeIntervalSince1970: 1_800_000_000))
        list.block("JUNJUN")
        try store.saveFriends(list)
        #expect(store.loadFriends() == list)
    }
}
