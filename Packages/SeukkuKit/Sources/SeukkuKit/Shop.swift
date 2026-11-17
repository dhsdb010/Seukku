import Foundation

// Sticker Shop: artists sell single stickers and packs (design/STICKER_SHOP.md).
// The catalog is local sample data until the shop server exists; payments go through the
// `PurchaseService` in the app (a test stub today, StoreKit 2 later).

/// A price in Korean won. 0 means free.
public struct Price: Codable, Hashable, Comparable, Sendable {
    public var won: Int
    public init(won: Int) { self.won = max(0, won) }
    public static let free = Price(won: 0)
    public var isFree: Bool { won == 0 }

    /// "₩2,200" or "Free".
    public var label: String {
        guard won > 0 else { return "Free" }
        let f = NumberFormatter()
        f.numberStyle = .decimal
        f.groupingSeparator = ","
        f.usesGroupingSeparator = true
        return "₩" + (f.string(from: NSNumber(value: won)) ?? "\(won)")
    }

    public static func < (a: Price, b: Price) -> Bool { a.won < b.won }
}

/// How a sticker is drawn until real artwork ships: a starter shape, a tint, and an optional word.
public struct StickerArt: Codable, Hashable, Sendable {
    public var shape: StarterSticker
    public var tint: String        // palette name or hex, read with Theme.tint(_:)
    public var word: String?
    public var background: String  // hex for the tile behind it
    public init(shape: StarterSticker, tint: String, word: String? = nil, background: String = "F5F5F5") {
        self.shape = shape; self.tint = tint; self.word = word; self.background = background
    }
}

public struct Artist: Codable, Hashable, Identifiable, Sendable {
    public var id: String
    public var name: String
    public var handle: String
    public var city: String
    public var bio: String
    public var color: String      // route-bullet colour (hex)
    public var followers: Int
    public init(id: String, name: String, handle: String, city: String, bio: String, color: String, followers: Int) {
        self.id = id; self.name = name; self.handle = handle; self.city = city; self.bio = bio; self.color = color; self.followers = followers
    }
    public var initial: String { String(name.prefix(1)).uppercased() }
}

public struct ShopSticker: Codable, Hashable, Identifiable, Sendable {
    public var id: String          // also the StoreKit product ID for a single purchase
    public var name: String
    public var art: StickerArt
    public var price: Price
    public var tags: [String]
    public init(id: String, name: String, art: StickerArt, price: Price, tags: [String] = []) {
        self.id = id; self.name = name; self.art = art; self.price = price; self.tags = tags
    }
}

public struct StickerPack: Codable, Hashable, Identifiable, Sendable {
    public var id: String          // also the StoreKit product ID
    public var title: String
    public var artistID: String
    public var summary: String
    public var cover: StickerArt
    public var price: Price
    public var stickers: [ShopSticker]
    public var tags: [String]
    public var addedOn: Date
    public init(id: String, title: String, artistID: String, summary: String, cover: StickerArt, price: Price,
                stickers: [ShopSticker], tags: [String] = [], addedOn: Date) {
        self.id = id; self.title = title; self.artistID = artistID; self.summary = summary; self.cover = cover
        self.price = price; self.stickers = stickers; self.tags = tags; self.addedOn = addedOn
    }

    /// What buying every sticker on its own would cost.
    public var singlesTotal: Price { Price(won: stickers.reduce(0) { $0 + $1.price.won }) }
}

/// A paid banner an artist runs on the Shop home, pointing at one of their packs.
public struct ShopAd: Codable, Hashable, Identifiable, Sendable {
    public var id: String
    public var artistID: String
    public var packID: String
    public var headline: String
    public var subline: String
    public var color: String       // banner fill (hex)
    public var starts: Date
    public var ends: Date
    public init(id: String, artistID: String, packID: String, headline: String, subline: String, color: String, starts: Date, ends: Date) {
        self.id = id; self.artistID = artistID; self.packID = packID; self.headline = headline; self.subline = subline
        self.color = color; self.starts = starts; self.ends = ends
    }
    public func isRunning(at date: Date) -> Bool { starts <= date && date < ends }
}

public struct ShopCatalog: Codable, Hashable, Sendable {
    public var artists: [Artist]
    public var packs: [StickerPack]
    public var ads: [ShopAd]
    public init(artists: [Artist], packs: [StickerPack], ads: [ShopAd]) {
        self.artists = artists; self.packs = packs; self.ads = ads
    }

    public func artist(_ id: String) -> Artist? { artists.first { $0.id == id } }
    public func pack(_ id: String) -> StickerPack? { packs.first { $0.id == id } }
    public func packs(by artistID: String) -> [StickerPack] {
        packs.filter { $0.artistID == artistID }.sorted { $0.addedOn > $1.addedOn }
    }
    /// The pack a single sticker belongs to.
    public func pack(containing stickerID: String) -> StickerPack? {
        packs.first { $0.stickers.contains { $0.id == stickerID } }
    }
    /// Banners that are live now, and only ones whose artist and pack still exist.
    public func runningAds(at date: Date) -> [ShopAd] {
        ads.filter { $0.isRunning(at: date) && artist($0.artistID) != nil && pack($0.packID)?.artistID == $0.artistID }
    }
    /// Newest packs first.
    public var newestPacks: [StickerPack] { packs.sorted { $0.addedOn > $1.addedOn } }

    public struct SearchResults: Hashable, Sendable {
        public var artists: [Artist]
        public var packs: [StickerPack]
        public var stickers: [ShopSticker]
        public var isEmpty: Bool { artists.isEmpty && packs.isEmpty && stickers.isEmpty }
    }

    /// Case-, accent- and width-insensitive search over names, handles, titles, words and tags.
    /// Every word of the query has to match somewhere on the item.
    public func search(_ query: String) -> SearchResults {
        let terms = Self.fold(query).split(whereSeparator: \.isWhitespace).map(String.init)
        guard !terms.isEmpty else { return SearchResults(artists: [], packs: [], stickers: []) }
        func matches(_ fields: [String]) -> Bool {
            let hay = fields.map(Self.fold)
            return terms.allSatisfy { t in hay.contains { $0.contains(t) } }
        }
        let foundArtists = artists.filter { matches([$0.name, $0.handle, $0.city]) }
        let foundPacks = packs.filter { p in matches([p.title, p.summary] + p.tags + [artist(p.artistID)?.name ?? ""]) }
        let foundStickers = packs.flatMap { p in
            p.stickers.filter { s in matches([s.name, s.art.word ?? ""] + s.tags + [p.title]) }
        }
        return SearchResults(artists: foundArtists, packs: foundPacks, stickers: foundStickers)
    }

    static func fold(_ s: String) -> String {
        s.folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: nil)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

/// What this person owns. A pack covers all of its stickers.
public struct ShopOwnership: Codable, Hashable, Sendable {
    public private(set) var productIDs: Set<String>
    public init(productIDs: Set<String> = []) { self.productIDs = productIDs }

    public mutating func record(_ productID: String) { productIDs.insert(productID) }

    public func owns(_ pack: StickerPack) -> Bool { productIDs.contains(pack.id) }
    public func owns(_ sticker: ShopSticker, in catalog: ShopCatalog) -> Bool {
        productIDs.contains(sticker.id) || catalog.pack(containing: sticker.id).map(owns) == true
    }

    /// What the pack still costs given the singles already bought from it (never below 0).
    public func remainingPrice(of pack: StickerPack) -> Price {
        guard !owns(pack) else { return .free }
        let spent = pack.stickers.filter { productIDs.contains($0.id) }.reduce(0) { $0 + $1.price.won }
        return Price(won: pack.price.won - spent)
    }
}

// MARK: - Artist uploads (future: reviewed by Seukku before going on sale)

public struct StickerSubmission: Codable, Hashable, Identifiable, Sendable {
    public enum Status: Codable, Hashable, Sendable {
        case draft
        case inReview(sentAt: Date)
        case approved(on: Date)
        case needsChanges(reason: String)
        case rejected(reason: String)

        public var title: String {
            switch self {
            case .draft: "Draft"
            case .inReview: "In review"
            case .approved: "Approved"
            case .needsChanges: "Needs changes"
            case .rejected: "Not accepted"
            }
        }
        public var canEdit: Bool {
            switch self { case .draft, .needsChanges: true; default: false }
        }
    }

    public var id: UUID
    public var title: String
    public var stickerCount: Int
    public var price: Price
    public var status: Status
    public init(id: UUID = UUID(), title: String, stickerCount: Int, price: Price, status: Status = .draft) {
        self.id = id; self.title = title; self.stickerCount = stickerCount; self.price = price; self.status = status
    }

    /// Rules checked before a submission can be sent for review.
    public enum Problem: Equatable, Sendable { case noTitle, noStickers, tooMany, singlePriceTooLow, packPriceTooLow }
    public static let minSingle = Price(won: 500), minPack = Price(won: 1_500), maxStickers = 24

    public var problems: [Problem] {
        var out: [Problem] = []
        if title.trimmingCharacters(in: .whitespaces).isEmpty { out.append(.noTitle) }
        if stickerCount < 1 { out.append(.noStickers) }
        if stickerCount > Self.maxStickers { out.append(.tooMany) }
        if !price.isFree {
            if stickerCount == 1, price < Self.minSingle { out.append(.singlePriceTooLow) }
            if stickerCount > 1, price < Self.minPack { out.append(.packPriceTooLow) }
        }
        return out
    }

    /// Sends a draft (or a fixed one) for review. Returns false if it can't be sent.
    @discardableResult
    public mutating func submit(at date: Date) -> Bool {
        guard status.canEdit, problems.isEmpty else { return false }
        status = .inReview(sentAt: date)
        return true
    }
}
