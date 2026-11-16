import CloudKit
import Foundation

/// How shows and reactions are stored in iCloud (CloudKit). Pure mapping, no network, so it's unit-testable.
///
/// - Each person keeps a custom zone `Shows` in their **private** database, holding their `Show` records and
///   the `Reaction` records they've made on friends' shows.
/// - The whole zone is shared read-only (`CKShare(recordZoneID:)`). The share link travels inside the invite
///   link / nearby friend card, so only invited friends ever get it.
/// - Friends read each other's zones from their **shared** database. A show's owner finds reactions to their
///   shows in their friends' zones.
public enum ShowCloud {
    public static let containerID = "iCloud.app.seukku"
    public static let zoneName = "Shows"
    public static let showType = "Show"
    public static let reactionType = "Reaction"

    public static func zoneID(owner: String = CKCurrentUserDefaultName) -> CKRecordZone.ID {
        CKRecordZone.ID(zoneName: zoneName, ownerName: owner)
    }

    // MARK: Shows

    public static func record(for post: ShowPost, authorCode: String, authorName: String, image: URL?,
                              zone: CKRecordZone.ID = zoneID()) -> CKRecord {
        let record = CKRecord(recordType: showType, recordID: CKRecord.ID(recordName: post.id.uuidString, zoneID: zone))
        record["caption"] = post.caption
        record["date"] = post.date
        record["authorCode"] = authorCode
        record["authorName"] = authorName
        record["showsStickers"] = post.showsStickers ? 1 : 0
        record["stickerCount"] = post.stickerCount
        if let image { record["image"] = CKAsset(fileURL: image) }
        return record
    }

    /// A friend's show. `imageID` is where the caller saved the downloaded image (nil if none).
    public static func post(from record: CKRecord, imageID: UUID?) -> ShowPost? {
        guard record.recordType == showType, let id = UUID(uuidString: record.recordID.recordName),
              let date = record["date"] as? Date else { return nil }
        return ShowPost(id: id, author: record["authorName"] as? String ?? "A friend",
                        authorCode: record["authorCode"] as? String, isMine: false, date: date,
                        caption: record["caption"] as? String ?? "",
                        showsStickers: (record["showsStickers"] as? Int ?? 1) == 1,
                        stickerCount: record["stickerCount"] as? Int ?? 0, imageID: imageID)
    }

    // MARK: Reactions

    /// One record per (reactor, show): saving again replaces the sticker, deleting removes the reaction.
    public static func reactionID(postID: UUID, zone: CKRecordZone.ID = zoneID()) -> CKRecord.ID {
        CKRecord.ID(recordName: "reaction-\(postID.uuidString)", zoneID: zone)
    }

    public static func reactionRecord(postID: UUID, ownerCode: String, fromName: String, fromCode: String,
                                      sticker: StarterSticker, zone: CKRecordZone.ID = zoneID()) -> CKRecord {
        let record = CKRecord(recordType: reactionType, recordID: reactionID(postID: postID, zone: zone))
        record["postID"] = postID.uuidString
        record["ownerCode"] = ownerCode
        record["fromName"] = fromName
        record["fromCode"] = fromCode
        record["sticker"] = sticker.rawValue
        return record
    }

    public struct IncomingReaction: Hashable, Sendable {
        public var postID: UUID
        public var ownerCode: String
        public var reaction: ShowReaction
    }

    public static func reaction(from record: CKRecord) -> IncomingReaction? {
        guard record.recordType == reactionType,
              let post = (record["postID"] as? String).flatMap(UUID.init(uuidString:)),
              let owner = record["ownerCode"] as? String,
              let sticker = (record["sticker"] as? String).flatMap(StarterSticker.init(rawValue:)) else { return nil }
        return IncomingReaction(postID: post, ownerCode: owner,
                                reaction: ShowReaction(from: record["fromName"] as? String ?? "A friend", sticker: sticker))
    }

    /// Puts friends' reactions on the right shows: mine get the reactions addressed to my code,
    /// and my own reactions stay as they are. One reaction per person per show.
    public static func merge(_ incoming: [IncomingReaction], into posts: [ShowPost], myCode: String) -> [ShowPost] {
        posts.map { post in
            guard post.isMine else { return post }
            var post = post
            let fromFriends = incoming.filter { $0.postID == post.id && $0.ownerCode == myCode }.map(\.reaction)
            let names = Set(fromFriends.map(\.from))
            post.reactions = post.reactions.filter { !names.contains($0.from) } + fromFriends
            return post
        }
    }
}
