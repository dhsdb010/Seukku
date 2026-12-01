import Foundation

/// Close friends (design/STRATEGY.md §2, §4.2; Figma v0.7 S1). Friends only join by an invite link, a QR code or
/// holding iPhones together. There is no search, no public profile and no follower count.

/// Who you are to a friend: a short code plus the name you chose. That's all an invite carries.
public struct FriendCard: Codable, Hashable, Sendable {
    public var code: String
    public var name: String
    /// The iCloud share link for this person's shows (read-only). Only friends ever get it.
    public var shareURL: URL?

    public static let nameLimit = 24

    public init(code: String, name: String, shareURL: URL? = nil) {
        self.code = code.uppercased()
        self.shareURL = InviteLink.isICloudShare(shareURL) ? shareURL : nil
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        self.name = String((trimmed.isEmpty ? "A friend" : trimmed).prefix(Self.nameLimit))
    }

    /// Codes are 6 characters from an alphabet without look-alikes (no 0/O, 1/I).
    public static let alphabet = Array("ABCDEFGHJKLMNPQRSTUVWXYZ23456789")
    public static func newCode() -> String { String((0..<6).map { _ in alphabet.randomElement()! }) }
    public static func isValidCode(_ code: String) -> Bool {
        code.count == 6 && code.uppercased().allSatisfy { alphabet.contains($0) }
    }
}

public struct Friend: Codable, Hashable, Sendable, Identifiable {
    public enum Via: String, Codable, Sendable { case link, nearby }

    public var card: FriendCard
    public var addedOn: Date
    public var via: Via
    public var id: String { card.code }
    public var name: String { card.name }

    public init(card: FriendCard, addedOn: Date = .now, via: Via) {
        self.card = card
        self.addedOn = addedOn
        self.via = via
    }
}

/// Invite links: `seukku://invite?c=K7Q2MD&n=Mina`.
/// (A web link such as https://seukku.app/i/… needs a domain with Universal Links; this parses that form too.)
public enum InviteLink {
    public static func url(for card: FriendCard) -> URL {
        var c = URLComponents()
        c.scheme = "seukku"
        c.host = "invite"
        c.queryItems = [URLQueryItem(name: "c", value: card.code), URLQueryItem(name: "n", value: card.name)]
        if let share = card.shareURL { c.queryItems?.append(URLQueryItem(name: "s", value: share.absoluteString)) }
        return c.url!
    }

    public static func card(from url: URL) -> FriendCard? {
        guard let c = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return nil }
        let isInvite = (c.scheme == "seukku" && c.host == "invite") || c.path.hasPrefix("/i") || c.path.hasPrefix("/invite")
        guard isInvite, let code = c.queryItems?.first(where: { $0.name == "c" })?.value,
              FriendCard.isValidCode(code) else { return nil }
        let name = c.queryItems?.first(where: { $0.name == "n" })?.value ?? ""
        let share = c.queryItems?.first(where: { $0.name == "s" })?.value.flatMap(URL.init(string:))
        return FriendCard(code: code, name: name, shareURL: share)
    }

    /// Only real iCloud share links are accepted from an invite (never an arbitrary web address).
    public static func isICloudShare(_ url: URL?) -> Bool {
        guard let url, url.scheme == "https", let host = url.host?.lowercased() else { return false }
        return host == "www.icloud.com" || host == "icloud.com"
    }

    /// The message that goes with a shared link.
    public static func message(for card: FriendCard) -> String {
        "Be my close friend on Seukku 💌 Tap to add me: \(url(for: card).absoluteString)"
    }
}

/// The friend list rules: no duplicates, no adding yourself, a cap of 20, and blocked people stay out.
public struct FriendList: Codable, Hashable, Sendable {
    public static let limit = 20

    public private(set) var friends: [Friend] = []
    public private(set) var blocked: Set<String> = []

    public init(friends: [Friend] = [], blocked: Set<String> = []) {
        self.friends = friends
        self.blocked = blocked
    }

    public enum AddResult: Equatable, Sendable { case added, alreadyFriends, updatedName, isYou, blocked, full }

    @discardableResult
    public mutating func add(_ card: FriendCard, myCode: String, via: Friend.Via, now: Date = .now) -> AddResult {
        if card.code == myCode.uppercased() { return .isYou }
        if blocked.contains(card.code) { return .blocked }
        if let i = friends.firstIndex(where: { $0.id == card.code }) {
            // A newer share link always replaces the old one; it doesn't count as a change the person sees.
            if let share = card.shareURL { friends[i].card.shareURL = share }
            guard friends[i].card.name != card.name else { return .alreadyFriends }
            friends[i].card.name = card.name
            return .updatedName
        }
        guard friends.count < Self.limit else { return .full }
        friends.append(Friend(card: card, addedOn: now, via: via))
        return .added
    }

    public mutating func remove(_ code: String) { friends.removeAll { $0.id == code } }

    public mutating func block(_ code: String) {
        remove(code)
        blocked.insert(code)
    }
}

/// Invite rewards (the Retro playbook, STRATEGY.md §4.3): 3 friends → a holo pack, 10 → a year of Seukku+.
public enum InviteRewards {
    public static let holoPack = 3
    public static let yearOfPlus = 10

    /// The next goal and how far along you are, e.g. (2, 3, "a holo pack"). Nil once both are earned.
    public static func next(friends: Int) -> (have: Int, need: Int, reward: String)? {
        if friends < holoPack { return (friends, holoPack, "a holo pack") }
        if friends < yearOfPlus { return (friends, yearOfPlus, "a year of Seukku+") }
        return nil
    }
}

public extension SharedStore {
    var friendsURL: URL { rootURL.appendingPathComponent("friends.json") }
    func loadFriends() -> FriendList { read(FriendList.self, from: friendsURL) ?? FriendList() }
    func saveFriends(_ list: FriendList) throws { try write(list, to: friendsURL) }
}

extension FriendCard: Identifiable {
    public var id: String { code }
}
