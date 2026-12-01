import CloudKit
import Foundation
import Testing
@testable import SeukkuKit

@Suite struct ShowCloudTests {
    let t0 = Date(timeIntervalSince1970: 1_800_000_000)

    @Test func showRecordRoundTrips() throws {
        let post = ShowPost(date: t0, caption: "exam week ✿", showsStickers: false, stickerCount: 7)
        let record = ShowCloud.record(for: post, authorCode: "K7Q2MD", authorName: "Mina", image: nil)
        #expect(record.recordType == "Show")
        #expect(record.recordID.zoneID.zoneName == "Shows")
        let back = try #require(ShowCloud.post(from: record, imageID: post.id))
        #expect(back.id == post.id && back.date == t0 && back.caption == "exam week ✿")
        #expect(back.author == "Mina" && back.authorCode == "K7Q2MD" && !back.isMine)
        #expect(!back.showsStickers && back.stickerCount == 7 && back.imageID == post.id)
    }

    @Test func reactionRecordsAreOnePerShow() throws {
        let postID = UUID()
        let a = ShowCloud.reactionRecord(postID: postID, ownerCode: "K7Q2MD", fromName: "Jun", fromCode: "JUN222", sticker: .heart)
        let b = ShowCloud.reactionRecord(postID: postID, ownerCode: "K7Q2MD", fromName: "Jun", fromCode: "JUN222", sticker: .star)
        #expect(a.recordID == b.recordID)        // saving again replaces the sticker
        let back = try #require(ShowCloud.reaction(from: b))
        #expect(back.postID == postID && back.ownerCode == "K7Q2MD" && back.reaction == ShowReaction(from: "Jun", sticker: .star))
    }

    @Test func friendsReactionsLandOnMyShowsOnly() {
        let mine = ShowPost(caption: "mine", reactions: [ShowReaction(from: "Jun", sticker: .cloud)])
        let theirs = ShowPost(author: "Mina", isMine: false, caption: "theirs")
        let incoming = [
            ShowCloud.IncomingReaction(postID: mine.id, ownerCode: "MEME22", reaction: ShowReaction(from: "Jun", sticker: .heart)),
            ShowCloud.IncomingReaction(postID: mine.id, ownerCode: "MEME22", reaction: ShowReaction(from: "Mina", sticker: .star)),
            ShowCloud.IncomingReaction(postID: mine.id, ownerCode: "OTHER2", reaction: ShowReaction(from: "Sora", sticker: .star)),
            ShowCloud.IncomingReaction(postID: theirs.id, ownerCode: "MEME22", reaction: ShowReaction(from: "Jun", sticker: .heart)),
        ]
        let merged = ShowCloud.merge(incoming, into: [mine, theirs], myCode: "MEME22")
        #expect(Set(merged[0].reactions) == [ShowReaction(from: "Jun", sticker: .heart), ShowReaction(from: "Mina", sticker: .star)])
        #expect(merged[1].reactions.isEmpty)
    }

    @Test func invitesCarryOnlyICloudShareLinks() throws {
        let share = URL(string: "https://www.icloud.com/share/0abcDEF#Seukku")!
        let card = FriendCard(code: "K7Q2MD", name: "Mina", shareURL: share)
        let back = try #require(InviteLink.card(from: InviteLink.url(for: card)))
        #expect(back.shareURL == share)
        #expect(FriendCard(code: "K7Q2MD", name: "Mina", shareURL: URL(string: "https://evil.example/share")).shareURL == nil)
        #expect(FriendCard(code: "K7Q2MD", name: "Mina", shareURL: URL(string: "http://www.icloud.com/share/x")).shareURL == nil)
    }

    @Test func newerShareLinkReplacesTheOld() {
        var list = FriendList()
        list.add(FriendCard(code: "K7Q2MD", name: "Mina"), myCode: "MEME22", via: .link)
        let share = URL(string: "https://www.icloud.com/share/new")!
        #expect(list.add(FriendCard(code: "K7Q2MD", name: "Mina", shareURL: share), myCode: "MEME22", via: .link) == .alreadyFriends)
        #expect(list.friends.first?.card.shareURL == share)
    }
}
