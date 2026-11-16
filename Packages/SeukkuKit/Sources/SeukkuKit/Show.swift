import Foundation

/// The Show page (design/STRATEGY.md §5, Figma v0.7 P1–P3): you show your Lock Screen to close friends only.
/// No likes and no counts: friends react with a sticker.

/// A sticker reaction: one per person per show (reacting again replaces it).
public struct ShowReaction: Codable, Hashable, Sendable {
    public var from: String
    public var sticker: StarterSticker

    public init(from: String, sticker: StarterSticker) {
        self.from = from
        self.sticker = sticker
    }
}

public struct ShowPost: Codable, Hashable, Sendable, Identifiable {
    public var id: UUID
    /// "You" for your own shows, otherwise the friend's name.
    public var author: String
    /// The author's friend code (set on shows that come from iCloud).
    public var authorCode: String?
    public var isMine: Bool
    public var date: Date
    public var caption: String
    /// Whether friends see which stickers you used.
    public var showsStickers: Bool
    public var stickerCount: Int
    /// Rendered Lock Screen PNG in the App Group (`SharedStore.showImageURL`). Nil for samples.
    public var imageID: UUID?
    /// Background tint for a show without an image (sample friends).
    public var tint: String?
    public var reactions: [ShowReaction]

    public static let captionLimit = 60

    public init(id: UUID = UUID(), author: String = "You", authorCode: String? = nil, isMine: Bool = true, date: Date = .now, caption: String,
                showsStickers: Bool = true, stickerCount: Int = 0, imageID: UUID? = nil, tint: String? = nil,
                reactions: [ShowReaction] = []) {
        self.id = id
        self.author = author
        self.authorCode = authorCode
        self.isMine = isMine
        self.date = date
        self.caption = String(caption.trimmingCharacters(in: .whitespacesAndNewlines).prefix(Self.captionLimit))
        self.showsStickers = showsStickers
        self.stickerCount = stickerCount
        self.imageID = imageID
        self.tint = tint
        self.reactions = reactions
    }

    /// Adds `from`'s reaction, replacing their old one. Reacting with the same sticker again removes it.
    public mutating func react(from person: String, with sticker: StarterSticker) {
        if let i = reactions.firstIndex(where: { $0.from == person }) {
            let same = reactions[i].sticker == sticker
            reactions.remove(at: i)
            if same { return }
        }
        reactions.append(ShowReaction(from: person, sticker: sticker))
    }

    public func reaction(from person: String) -> StarterSticker? { reactions.first { $0.from == person }?.sticker }
}

public enum ShowFeed {
    /// Newest first.
    public static func sorted(_ posts: [ShowPost]) -> [ShowPost] { posts.sorted { $0.date > $1.date } }

    /// "Your turn" shows until you've shown your Lock Screen today.
    public static func hasShownToday(_ posts: [ShowPost], now: Date = .now, calendar: Calendar = .current) -> Bool {
        posts.contains { $0.isMine && calendar.isDate($0.date, inSameDayAs: now) }
    }
}

public extension SharedStore {
    var showsURL: URL { rootURL.appendingPathComponent("shows.json") }
    func showImageURL(_ id: UUID) -> URL { rootURL.appendingPathComponent("Shows/\(id.uuidString).png") }
    func loadShows() -> [ShowPost] { read([ShowPost].self, from: showsURL) ?? [] }
    func saveShows(_ posts: [ShowPost]) throws {
        try FileManager.default.createDirectory(at: rootURL.appendingPathComponent("Shows"), withIntermediateDirectories: true)
        try write(ShowFeed.sorted(posts), to: showsURL)
    }
}
