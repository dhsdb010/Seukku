import Foundation

/// A sticker given to a friend: always a copy, and it always says who it came from (design/STRATEGY.md §5).
public struct StickerGift: Codable, Hashable, Sendable, Identifiable {
    public var id: UUID
    public var title: String
    public var from: String
    public var madeOn: Date
    /// The sticker PNG (sent at 512 px). Nil for starter shapes, which travel as `starter` + `tint`.
    public var imagePNG: Data?
    public var starter: StarterSticker
    public var tint: String

    public init(id: UUID = UUID(), title: String, from: String, madeOn: Date, imagePNG: Data?, starter: StarterSticker, tint: String) {
        self.id = id
        self.title = title
        self.from = from
        self.madeOn = madeOn
        self.imagePNG = imagePNG
        self.starter = starter
        self.tint = tint
    }
}

/// What two phones send each other while swapping, over the local connection.
public enum SwapMessage: Codable, Sendable {
    /// The Nearby Interaction discovery token (archived), so each phone can measure the distance.
    case token(Data)
    case gift(StickerGift)
    /// The receiver got it; the giver can show "Given".
    case thanks(UUID)
    /// Adding each other as close friends, face to face.
    case card(FriendCard)

    public func encoded() throws -> Data { try JSONEncoder().encode(self) }
    public static func decode(_ data: Data) throws -> SwapMessage { try JSONDecoder().decode(SwapMessage.self, from: data) }
}

/// Decides when two iPhones are "touching", top to top, like NameDrop: the measured distance has to stay
/// under the threshold for a few readings in a row, so a phone swinging past doesn't send by accident.
public struct TouchDetector: Sendable {
    public var threshold: Float
    public var needed: Int
    private var streak = 0
    public private(set) var fired = false

    public init(threshold: Float = 0.12, needed: Int = 3) {
        self.threshold = threshold
        self.needed = needed
    }

    /// Feed each distance reading (metres; nil = lost). Returns true exactly once, when the touch happens.
    public mutating func update(distance: Float?) -> Bool {
        guard !fired else { return false }
        guard let distance, distance <= threshold else { streak = 0; return false }
        streak += 1
        if streak >= needed { fired = true; return true }
        return false
    }

    public mutating func reset() { streak = 0; fired = false }
}

/// Which of two phones sends the connection invite, so they don't invite each other at the same time.
public enum SwapRole {
    public static func shouldInvite(myID: String, peerID: String) -> Bool { myID < peerID }
}
