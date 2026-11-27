import Foundation
import Observation
import SwiftUI
import SeukkuKit
import UIKit
import WidgetKit

/// A sticker in the Sticker Book. `imageID` points at a real cutout PNG in the App Group;
/// starter shapes stand in when there is none (sample data, Simulator).
struct CollectedSticker: Identifiable, Hashable {
    let id = UUID()
    var shape: StarterSticker
    var tint: String
    var date: Date
    var prompt: String
    var imageID: UUID? = nil
    /// Set when a friend gave you this sticker.
    var fromName: String? = nil
    /// Focus stickers develop while you focus: below 1 the block ended early and it stopped there.
    var developed: Double = 1
    /// A finished focus sticker carries the holo foil rim.
    var holo = false
}

/// App-wide state. MVP keeps it in memory + App Group JSON; SwiftData arrives with the Sticker Book persistence task.
@Observable @MainActor
final class AppModel {
    var countdown: Countdown
    var board: Board
    var snapSettings = SnapSettings.default
    var snapStreak: Int
    var stickers: [CollectedSticker]
    var todos: [TodoSnapshot]
    var nextEvent: EventSnapshot?
    var showsCountdownRing = true
    var showsLiveActivity = true
    var showsInlineDate = false
    /// When the Shortcut last fetched the wallpaper (i.e. the Lock Screen really changed).
    var lastSynced: Date?
    /// When Apply last saved a design (it reaches the Lock Screen only once the Shortcut runs).
    var lastApplied: Date?
    /// The current or last focus block (shared with the widget button and Live Activity).
    var focus: FocusSession?
    /// Shows of your Lock Screen and your close friends' (newest first).
    var shows: [ShowPost] = []
    /// Close friends, added by invite link, QR or holding iPhones together. `-sampleFriends` fills it for design review.
    var friendList = FriendList()
    var closeFriends: [Friend] { friendList.friends }
    /// iCloud sharing of shows between friends (off until the build is set up for iCloud).
    var cloudStatus: ShowSync.Status = .off
    var isSyncing = false
    @ObservationIgnored let cloud = ShowSync()
    @ObservationIgnored private let samples = ProcessInfo.processInfo.arguments.contains("-sampleFriends")

    private let store = SharedStore.shared
    /// When the app last wrote the snapshot; widget edits newer than this are pulled back in.
    @ObservationIgnored private var lastPublishedAt = Date.distantPast
    @ObservationIgnored private var imageCache: [UUID: UIImage] = [:]

    init() {
        // Start from what the user saved (falls back to sample data on first launch).
        let snapshot = store.loadSnapshot()
        countdown = snapshot.countdown ?? WidgetSnapshot.placeholder.countdown!
        todos = snapshot.todos
        nextEvent = snapshot.nextEvent
        snapStreak = snapshot.snapStreak
        board = store.read(Board.self, from: store.boardURL) ?? Self.sampleBoard
        let cal = Calendar.current
        let items: [(StarterSticker, String)] = [
            (.mug, "something blue"), (.cloud, "something soft"), (.heart, "something red"),
            (.star, "something shiny"), (.cloud, "a sky color"), (.heart, "something cute"), (.star, "something tiny"),
        ]
        stickers = items.enumerated().map { i, item in
            CollectedSticker(shape: item.0, tint: i == 0 ? "snapBlue" : item.0.defaultTintName,
                             date: cal.date(byAdding: .day, value: -(i + 1), to: .now)!, prompt: item.1)
        }
        refreshSyncState()
        focus = store.loadFocus()
        shows = store.loadShows()
        loadShop()
        loadGoal()
        friendList = store.loadFriends()
        if ProcessInfo.processInfo.arguments.contains("-sampleFriends") {
            for (code, name) in [("MNA222", "Mina"), ("JUNJUN", "Jun"), ("SQRA77", "Sora"), ("HAEUN8", "Haeun")] {
                friendList.add(FriendCard(code: code, name: name), myCode: "", via: .link)
            }
            shows = ShowFeed.sorted(shows + Self.sampleShows())
        }
    }

    var template: Template { Recommendations.template(id: board.templateID) }

    /// Pulls changes the widgets made (to-do checks) since the app last published.
    func pullWidgetChanges() {
        let disk = store.loadSnapshot()
        guard disk.updatedAt > lastPublishedAt else { return }
        for i in todos.indices {
            if let d = disk.todos.first(where: { $0.id == todos[i].id }) { todos[i].isDone = d.isDone }
        }
    }

    /// Writes the widget snapshot and asks WidgetKit to refresh. Merges widget edits first so they are never overwritten.
    func publishToWidgets() {
        pullWidgetChanges()
        let snapshot = WidgetSnapshot(countdown: countdown, nextEvent: nextEvent, todos: todos, snapStreak: snapStreak)
        try? store.saveSnapshot(snapshot)
        try? store.write(board, to: store.boardURL)
        lastPublishedAt = snapshot.updatedAt
        WidgetCenter.shared.reloadAllTimelines()
    }

    func addLayer(_ kind: LayerKind, width: CGFloat) {
        board.layers.append(CanvasLayer(kind: kind, center: CGPoint(x: 0.5, y: 0.55), width: width))
    }

    func applyTemplate(_ t: Template) { board.templateID = t.id }

    /// Saves a Daily Snap to the Sticker Book (keeping the real cutout PNG) and returns its image ID.
    /// The streak counts days, not snaps.
    @discardableResult
    func addSnapSticker(image: UIImage?, prompt: String, now: Date = .now) -> UUID? {
        var imageID: UUID?
        if let image, let data = image.pngData() {
            let id = UUID()
            if (try? data.write(to: store.stickerURL(id))) != nil {
                imageID = id
                imageCache[id] = image
            }
        }
        // The streak counts days, not snaps. The last snap day is saved, because stickers themselves
        // aren't kept between launches yet and the streak is: without it a relaunch would count today twice.
        let defaults = UserDefaults(suiteName: SharedStore.appGroupID)
        let lastSnapDay = defaults?.object(forKey: "lastSnapDay") as? Date
        let alreadySnappedToday = lastSnapDay.map { Calendar.current.isDate($0, inSameDayAs: now) } ?? false
            || stickers.contains { $0.fromName == nil && $0.imageID != nil && Calendar.current.isDate($0.date, inSameDayAs: now) }
        stickers.insert(CollectedSticker(shape: .mug, tint: "snapBlue", date: now, prompt: prompt, imageID: imageID), at: 0)
        if !alreadySnappedToday { snapStreak += 1 }
        defaults?.set(now, forKey: "lastSnapDay")
        return imageID
    }

    /// Cached cutout image (avoids disk reads during canvas drags).
    func stickerImage(_ id: UUID) -> UIImage? {
        if let cached = imageCache[id] { return cached }
        let image = UIImage(contentsOfFile: store.stickerURL(id).path)
        imageCache[id] = image
        return image
    }

    // MARK: Lock Screen sync

    static let wallpaperFetchedKey = "wallpaperFetchedAt"
    static let wallpaperAppliedKey = "wallpaperAppliedAt"

    func refreshSyncState() {
        let defaults = UserDefaults(suiteName: SharedStore.appGroupID)
        lastSynced = defaults?.object(forKey: Self.wallpaperFetchedKey) as? Date
        lastApplied = defaults?.object(forKey: Self.wallpaperAppliedKey) as? Date
    }

    func markApplied(now: Date = .now) {
        UserDefaults(suiteName: SharedStore.appGroupID)?.set(now, forKey: Self.wallpaperAppliedKey)
        lastApplied = now
    }

    // MARK: Swap

    /// A copy of a sticker to give away (the PNG is sent at 512 px).
    func gift(from sticker: CollectedSticker) -> StickerGift {
        var png: Data?
        if let id = sticker.imageID, let image = stickerImage(id) {
            let side: CGFloat = 512
            let small = UIGraphicsImageRenderer(size: CGSize(width: side, height: side)).image { _ in
                image.draw(in: CGRect(x: 0, y: 0, width: side, height: side))
            }
            png = small.pngData()
        }
        let me = UserDefaults.standard.string(forKey: "swapName").flatMap { $0.isEmpty ? nil : $0 } ?? "A friend"
        let title = sticker.prompt.prefix(1).uppercased() + sticker.prompt.dropFirst()
        return StickerGift(title: title, from: me, madeOn: sticker.date, imagePNG: png, starter: sticker.shape, tint: sticker.tint)
    }

    /// Adds a received gift to the Sticker Book. It doesn't count toward your snap streak.
    func addGift(_ gift: StickerGift, now: Date = .now) {
        var imageID: UUID?
        if let data = gift.imagePNG, let image = UIImage(data: data) {
            let id = UUID()
            if (try? data.write(to: store.stickerURL(id))) != nil { imageID = id; imageCache[id] = image }
        }
        stickers.insert(CollectedSticker(shape: gift.starter, tint: gift.tint, date: now, prompt: gift.title,
                                         imageID: imageID, fromName: gift.from), at: 0)
    }

    // MARK: Show

    /// Shows your current Lock Screen to close friends (saved on this phone; delivery comes with friend sharing).
    @discardableResult
    func postShow(caption: String, showsStickers: Bool, image: UIImage?) -> ShowPost {
        var imageID: UUID?
        if let data = image?.pngData() {
            let id = UUID()
            try? FileManager.default.createDirectory(at: store.showImageURL(id).deletingLastPathComponent(), withIntermediateDirectories: true)
            if (try? data.write(to: store.showImageURL(id))) != nil {
                imageID = id
                if let image { imageCache[id] = image }
            }
        }
        let post = ShowPost(caption: caption, showsStickers: showsStickers, stickerCount: board.layers.count, imageID: imageID)
        shows = ShowFeed.sorted([post] + shows)
        try? store.saveShows(shows.filter { $0.isMine })
        if cloudStatus == .ready {
            let code = inviteCode, name = myName
            Task { try? await cloud.publish(post, myCode: code, myName: name.isEmpty ? "A friend" : name) }
        }
        return post
    }

    func react(to postID: UUID, with sticker: StarterSticker) {
        guard let i = shows.firstIndex(where: { $0.id == postID }) else { return }
        shows[i].react(from: "You", with: sticker)
        try? store.saveShows(shows.filter { $0.isMine })
        // Reactions to a friend's show go to iCloud, so they see it.
        let post = shows[i]
        if !post.isMine, cloudStatus == .ready {
            let chosen = post.reaction(from: "You"), code = inviteCode, name = myName
            Task { try? await cloud.setReaction(chosen, on: post, myCode: code, myName: name.isEmpty ? "A friend" : name) }
        }
    }

    func showImage(_ id: UUID) -> UIImage? {
        if let cached = imageCache[id] { return cached }
        let image = UIImage(contentsOfFile: store.showImageURL(id).path)
        imageCache[id] = image
        return image
    }

    /// Your Lock Screen as friends will see it: wallpaper, stickers and the clock and widgets.
    func renderLockScreen() -> UIImage? {
        let size = SafeZones.referenceSize
        let renderer = ImageRenderer(content: LockScreenView(now: .now).environment(self).frame(width: size.width, height: size.height))
        renderer.scale = 2
        return renderer.uiImage
    }

    /// Your friend code: made once, kept on this phone.
    var inviteCode: String {
        let key = "inviteCode"
        if let code = UserDefaults.standard.string(forKey: key), FriendCard.isValidCode(code) { return code }
        let code = FriendCard.newCode()
        UserDefaults.standard.set(code, forKey: key)
        return code
    }

    // MARK: Close friends

    /// The name friends see (set in Friends → Swaps or Close friends).
    var myName: String { UserDefaults.standard.string(forKey: "swapName") ?? "" }
    /// My card, with my iCloud share link once there is one (so friends can see my shows).
    var myCard: FriendCard {
        FriendCard(code: inviteCode, name: myName,
                   shareURL: UserDefaults.standard.string(forKey: "showsShareURL").flatMap(URL.init(string:)))
    }

    @discardableResult
    func addFriend(_ card: FriendCard, via: Friend.Via) -> FriendList.AddResult {
        let result = friendList.add(card, myCode: inviteCode, via: via)
        try? store.saveFriends(friendList)
        if card.shareURL != nil, ShowSync.isEnabled { Task { await refreshFromCloud() } }
        return result
    }

    // MARK: iCloud

    /// Makes sure my shows are shared, joins any friend's shows I haven't joined yet, and pulls in their shows
    /// and their reactions to mine.
    func refreshFromCloud() async {
        cloudStatus = await cloud.status()
        guard cloudStatus == .ready, !isSyncing else { return }
        isSyncing = true
        defer { isSyncing = false }
        do {
            if UserDefaults.standard.string(forKey: "showsShareURL") == nil, let url = try await cloud.myShareURL() {
                UserDefaults.standard.set(url.absoluteString, forKey: "showsShareURL")
            }
            var joined = Set(UserDefaults.standard.stringArray(forKey: "joinedShares") ?? [])
            for friend in closeFriends {
                guard let url = friend.card.shareURL, !joined.contains(url.absoluteString) else { continue }
                try await cloud.accept(url)
                joined.insert(url.absoluteString)
            }
            UserDefaults.standard.set(Array(joined), forKey: "joinedShares")
            let fetched = try await cloud.fetchFriends()
            // Only show people who are still close friends (removed or blocked friends drop out).
            let codes = Set(closeFriends.map(\.id))
            let friendPosts = fetched.posts.filter { $0.authorCode.map(codes.contains) ?? false }
            // Reactions only come from zones I've joined, i.e. from friends.
            let mine = ShowCloud.merge(fetched.reactionsToMine, into: shows.filter(\.isMine), myCode: inviteCode)
            shows = ShowFeed.sorted(mine + friendPosts + (samples ? Self.sampleShows() : []))
        } catch {
            cloudStatus = .failed(error.localizedDescription)
        }
    }

    func removeFriend(_ code: String) {
        friendList.remove(code)
        try? store.saveFriends(friendList)
    }

    func blockFriend(_ code: String) {
        friendList.block(code)
        try? store.saveFriends(friendList)
    }

    static func sampleShows(now: Date = .now) -> [ShowPost] {
        [("Mina", "E8467C", "D-12 💪", 2), ("Jun", "139240", "", 5), ("Sora", "FF6B00", "new stickers ✿", 26), ("Haeun", "111111", "", 30)]
            .map { name, tint, caption, hours in
                ShowPost(author: name, isMine: false, date: now.addingTimeInterval(-Double(hours) * 3600), caption: caption,
                         stickerCount: 5, tint: tint, reactions: name == "Mina" ? [ShowReaction(from: "Jun", sticker: .heart)] : [])
            }
    }

    // MARK: Focus timer

    /// Re-reads the session: it may have been started or ended from the Lock Screen.
    func refreshFocus() { focus = store.loadFocus() }

    func startFocus(minutes: Int, style: FocusStyle = .ruler, reward: FocusReward = .preferred,
                    planned: FocusSession.PlannedRef? = nil) async {
        reward.savePreferred()
        // A planned block names the pack sticker it earns on the Live Activity.
        let badge = packProgress.map { p in
            p.next.holo ? "Holo sticker \(p.next.index + 1)" : "Sticker \(p.next.index + 1) of \(p.size)"
        }
        focus = await FocusController.start(minutes: minutes, style: style, reward: reward, planned: planned, badge: badge)
        WidgetCenter.shared.reloadAllTimelines()
    }

    func setFocusRemaining(minutes: Int) async {
        if let s = await FocusController.setRemaining(minutes: minutes) { focus = s }
        WidgetCenter.shared.reloadAllTimelines()
    }

    func endFocusEarly() async {
        await FocusController.endEarly()
        refreshFocus()
        WidgetCenter.shared.reloadAllTimelines()
    }

    /// Gives the block's sticker once (design/FOCUS_TIMER.md §13.3): the full holo sticker for a finished
    /// block, a half-developed one for a block ended early after 5+ minutes, or nothing.
    /// Returns nil when there was nothing to claim (still running, or already given).
    @discardableResult
    func claimFocusReward(now: Date = .now) -> FocusReward.Outcome? {
        refreshFocus()
        guard var session = focus, !session.isRewarded,
              session.isComplete(at: now) || session.endedEarlyAt != nil else { return nil }
        let fullToday = stickers.filter { $0.holo && Calendar.current.isDate($0.date, inSameDayAs: now) }.count
        let outcome = FocusReward.outcome(for: session, at: now, fullToday: fullToday)
        // A planned block finished in full also adds the next sticker of the goal's pack.
        if let ref = session.planned, let planned = plan?.sessions().first(where: { $0.id == ref.sessionID }),
           PackProgress.earnsSticker(session, for: planned, at: now) {
            awardPackSticker(for: planned.id, now: now)
        }
        session.isRewarded = true
        try? store.saveFocus(session)
        focus = session
        switch outcome {
        case .full(let r):
            stickers.insert(CollectedSticker(shape: r.shape, tint: r.tint, date: now,
                                             prompt: "Focus · \(session.minutes) min", holo: true), at: 0)
        case .unfinished(let r, let developed):
            let spent = Int((session.endedEarlyAt ?? now).timeIntervalSince(session.startDate) / 60)
            stickers.insert(CollectedSticker(shape: r.shape, tint: r.tint, date: now,
                                             prompt: "Focus · \(spent) of \(session.minutes) min", developed: developed), at: 0)
        case .nothing:
            break
        }
        if session.isComplete(at: now) { Task { await FocusController.finishIfDue(now: now) } }
        WidgetCenter.shared.reloadAllTimelines()
        return outcome
    }

    static let sampleBoard = Board(name: "Exam week", templateID: "exam-countdown", layers: [
        CanvasLayer(kind: .photo(assetName: nil, caption: "study buddy ♡"), center: CGPoint(x: 0.28, y: 0.485), width: 0.37, rotationDegrees: 6),
        CanvasLayer(kind: .tape(tint: "mint"), center: CGPoint(x: 0.27, y: 0.375), width: 0.27, rotationDegrees: 8),
        CanvasLayer(kind: .starter(.star, tint: "butter"), center: CGPoint(x: 0.82, y: 0.39), width: 0.2, rotationDegrees: -10),
        CanvasLayer(kind: .starter(.heart, tint: "pink"), center: CGPoint(x: 0.585, y: 0.41), width: 0.15, rotationDegrees: 12),
        CanvasLayer(kind: .starter(.mug, tint: "lilac"), center: CGPoint(x: 0.73, y: 0.566), width: 0.27),
        CanvasLayer(kind: .starter(.cloud, tint: "sky"), center: CGPoint(x: 0.83, y: 0.704), width: 0.17),
        CanvasLayer(kind: .word("one page at a time ✿"), center: CGPoint(x: 0.3, y: 0.7), width: 0.5, rotationDegrees: -4),
    ])

    // MARK: Goal (see AppModel+Goals.swift)

    var goal: FocusGoal?
    var plan: FocusPlan?
    var packProgress: PackProgress?

    // MARK: Sticker Shop

    @ObservationIgnored let shop = ShopCatalog.sample
    @ObservationIgnored private let purchases = ShopPurchases()
    var owned = ShopOwnership()
    var followedArtists: Set<String> = []
    var submissions: [StickerSubmission] = []

    private func loadShop() {
        let d = UserDefaults.standard
        if let data = d.data(forKey: "shopOwnership"), let o = try? JSONDecoder().decode(ShopOwnership.self, from: data) { owned = o }
        if let data = d.data(forKey: "shopSubmissions"), let s = try? JSONDecoder().decode([StickerSubmission].self, from: data) { submissions = s }
        followedArtists = Set(d.stringArray(forKey: "shopFollowed") ?? [])
    }

    private func saveShop() {
        let d = UserDefaults.standard
        d.set(try? JSONEncoder().encode(owned), forKey: "shopOwnership")
        d.set(try? JSONEncoder().encode(submissions), forKey: "shopSubmissions")
        d.set(Array(followedArtists), forKey: "shopFollowed")
    }

    /// Buys a whole pack (minus singles already owned) and puts its new stickers in the Sticker Book.
    func buy(_ pack: StickerPack) async throws {
        guard !owned.owns(pack) else { return }
        let newOnes = pack.stickers.filter { !owned.owns($0, in: shop) }
        try await purchases.purchase(productID: pack.id, price: owned.remainingPrice(of: pack))
        owned.record(pack.id)
        addToBook(newOnes, artist: shop.artist(pack.artistID))
        saveShop()
    }

    func buy(_ sticker: ShopSticker) async throws {
        guard !owned.owns(sticker, in: shop) else { return }
        try await purchases.purchase(productID: sticker.id, price: sticker.price)
        owned.record(sticker.id)
        addToBook([sticker], artist: shop.pack(containing: sticker.id).flatMap { shop.artist($0.artistID) })
        saveShop()
    }

    private func addToBook(_ items: [ShopSticker], artist: Artist?) {
        let now = Date.now
        for s in items.reversed() {
            stickers.insert(CollectedSticker(shape: s.art.shape, tint: s.art.tint, date: now, prompt: s.name,
                                             fromName: artist?.name), at: 0)
        }
    }

    func toggleFollow(_ artist: Artist) {
        if followedArtists.contains(artist.id) { followedArtists.remove(artist.id) } else { followedArtists.insert(artist.id) }
        saveShop()
    }

    /// Saves a submission; `send` moves it to In review if it passes the checks.
    @discardableResult
    func saveSubmission(_ submission: StickerSubmission, send: Bool) -> Bool {
        var s = submission
        let sent = send ? s.submit(at: .now) : true
        if let i = submissions.firstIndex(where: { $0.id == s.id }) { submissions[i] = s } else { submissions.insert(s, at: 0) }
        saveShop()
        return sent
    }
}
