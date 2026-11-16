import CloudKit
import Foundation
import SeukkuKit
import os

private let syncLog = Logger(subsystem: "app.seukku", category: "icloud")

/// Friends see each other's shows through iCloud (CloudKit sharing). See `ShowCloud` for the data layout.
///
/// iCloud needs a paid Apple Developer team, the iCloud capability with container `iCloud.app.seukku`,
/// and `SeukkuCloudKitEnabled` = YES in Info.plist (design/ICLOUD_SHARING.md). Until then this stays off and
/// never touches CloudKit, because a container that isn't in the entitlements would crash the app.
actor ShowSync {
    enum Status: Equatable, Sendable {
        case off              // not switched on in this build
        case noAccount        // not signed in to iCloud
        case ready
        case failed(String)
    }

    struct FriendShows: Sendable {
        var posts: [ShowPost]
        var reactionsToMine: [ShowCloud.IncomingReaction]
    }

    nonisolated static var isEnabled: Bool {
        Bundle.main.object(forInfoDictionaryKey: "SeukkuCloudKitEnabled") as? Bool == true
    }

    private var container: CKContainer?
    private var zoneReady = false
    private let store = SharedStore.shared

    private func ck() -> CKContainer? {
        guard Self.isEnabled else { return nil }
        if container == nil { container = CKContainer(identifier: ShowCloud.containerID) }
        return container
    }

    func status() async -> Status {
        guard let c = ck() else { return .off }
        do {
            switch try await c.accountStatus() {
            case .available: return .ready
            case .noAccount, .restricted: return .noAccount
            default: return .failed("iCloud isn't available right now.")
            }
        } catch {
            return .failed(error.localizedDescription)
        }
    }

    // MARK: My zone and share

    private func ensureZone() async throws {
        guard !zoneReady, let c = ck() else { return }
        _ = try await c.privateCloudDatabase.modifyRecordZones(saving: [CKRecordZone(zoneID: ShowCloud.zoneID())], deleting: [])
        zoneReady = true
    }

    /// The read-only share link for my shows (made once, then reused).
    func myShareURL() async throws -> URL? {
        guard let c = ck() else { return nil }
        try await ensureZone()
        let db = c.privateCloudDatabase
        let shareID = CKRecord.ID(recordName: CKRecordNameZoneWideShare, zoneID: ShowCloud.zoneID())
        if let existing = try? await db.record(for: shareID) as? CKShare, let url = existing.url { return url }
        let share = CKShare(recordZoneID: ShowCloud.zoneID())
        share.publicPermission = .readOnly   // only people with the link, which only friends get
        share[CKShare.SystemFieldKey.title] = "Seukku shows" as CKRecordValue
        let saved = try await db.modifyRecords(saving: [share], deleting: [])
        let url = (try saved.saveResults[shareID]?.get() as? CKShare)?.url
        syncLog.notice("Created the shows share")
        return url
    }

    // MARK: Publish

    func publish(_ post: ShowPost, myCode: String, myName: String) async throws {
        guard let c = ck() else { return }
        try await ensureZone()
        let image = post.imageID.map { store.showImageURL($0) }.flatMap { FileManager.default.fileExists(atPath: $0.path) ? $0 : nil }
        let record = ShowCloud.record(for: post, authorCode: myCode, authorName: myName, image: image)
        _ = try await c.privateCloudDatabase.modifyRecords(saving: [record], deleting: [], savePolicy: .allKeys)
    }

    /// Saves (or, with nil, removes) my reaction to a friend's show. It lives in my zone; they read it from there.
    func setReaction(_ sticker: StarterSticker?, on post: ShowPost, myCode: String, myName: String) async throws {
        guard let c = ck(), let owner = post.authorCode else { return }
        try await ensureZone()
        let db = c.privateCloudDatabase
        if let sticker {
            let record = ShowCloud.reactionRecord(postID: post.id, ownerCode: owner, fromName: myName, fromCode: myCode, sticker: sticker)
            _ = try await db.modifyRecords(saving: [record], deleting: [], savePolicy: .allKeys)
        } else {
            _ = try await db.modifyRecords(saving: [], deleting: [ShowCloud.reactionID(postID: post.id)])
        }
    }

    // MARK: Friends

    /// Joins a friend's shared zone from the share link in their invite.
    func accept(_ url: URL) async throws {
        guard let c = ck() else { return }
        let metadata = try await c.shareMetadata(for: url)
        _ = try await c.accept(metadata)
        syncLog.notice("Joined a friend's shows")
    }

    /// Every friend's shows (newest first), with images saved locally, plus their reactions to my shows.
    func fetchFriends() async throws -> FriendShows {
        guard let c = ck() else { return FriendShows(posts: [], reactionsToMine: []) }
        let db = c.sharedCloudDatabase
        var posts: [ShowPost] = []
        var reactions: [ShowCloud.IncomingReaction] = []
        for zone in try await db.allRecordZones() where zone.zoneID.zoneName == ShowCloud.zoneName {
            for type in [ShowCloud.showType, ShowCloud.reactionType] {
                let query = CKQuery(recordType: type, predicate: NSPredicate(value: true))
                let (results, _) = try await db.records(matching: query, inZoneWith: zone.zoneID, resultsLimit: 60)
                for case let (_, .success(record)) in results {
                    if type == ShowCloud.reactionType {
                        if let r = ShowCloud.reaction(from: record) { reactions.append(r) }
                    } else if let post = ShowCloud.post(from: record, imageID: saveImage(of: record)) {
                        posts.append(post)
                    }
                }
            }
        }
        return FriendShows(posts: ShowFeed.sorted(posts), reactionsToMine: reactions)
    }

    /// Copies a show's image out of CloudKit's cache into the App Group, named after the show.
    private func saveImage(of record: CKRecord) -> UUID? {
        guard let asset = record["image"] as? CKAsset, let source = asset.fileURL,
              let id = UUID(uuidString: record.recordID.recordName) else { return nil }
        let target = store.showImageURL(id)
        if !FileManager.default.fileExists(atPath: target.path) {
            try? FileManager.default.createDirectory(at: target.deletingLastPathComponent(), withIntermediateDirectories: true)
            try? FileManager.default.copyItem(at: source, to: target)
        }
        return id
    }
}
