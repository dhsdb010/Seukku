import Foundation

public extension ShopCatalog {
    /// Made-up artists and packs so the Shop can be designed and tested before the server exists.
    static let sample: ShopCatalog = {
        let day: TimeInterval = 86_400
        let base = Date(timeIntervalSince1970: 1_793_000_000)   // 2026-10-26
        func stickers(_ pack: String, _ items: [(String, StarterSticker, String, String?)], price: Int = 500, tags: [String] = []) -> [ShopSticker] {
            items.enumerated().map { i, item in
                ShopSticker(id: "app.seukku.sticker.\(pack).\(i + 1)", name: item.0,
                            art: StickerArt(shape: item.1, tint: item.2, word: item.3),
                            price: Price(won: price), tags: tags)
            }
        }
        let artists = [
            Artist(id: "mochi", name: "Mochi Studio", handle: "@mochistudio", city: "Seoul",
                   bio: "Pastel stickers for exam season, study desks and small wins.", color: "FF0099", followers: 2_140),
            Artist(id: "hana", name: "Hana Draws", handle: "@hanadraws", city: "Busan",
                   bio: "Running, rain and early mornings.", color: "0050EA", followers: 860),
            Artist(id: "tteok", name: "Tteok Lab", handle: "@tteoklab", city: "Daejeon",
                   bio: "Cosy desk things. Coffee, clouds, mugs.", color: "FFD51F", followers: 1_320),
            Artist(id: "jun", name: "Jun Ink", handle: "@junink", city: "Seoul",
                   bio: "Black ink, bold words.", color: "000000", followers: 410),
        ]
        let packs = [
            StickerPack(id: "app.seukku.pack.exam-season", title: "Exam Season", artistID: "mochi",
                        summary: "12 stickers for the last two weeks before finals: countdown stars, coffee and “you’ve got this”.",
                        cover: StickerArt(shape: .star, tint: "FF0099", word: "D-13", background: "FFD51F"),
                        price: Price(won: 2_200),
                        stickers: stickers("exam-season", [
                            ("D-13 star", .star, "FF0099", "D-13"), ("A+", .heart, "0050EA", "A+"), ("Go!", .star, "FFD51F", "GO!"),
                            ("Last page", .cloud, "A0C4FF", "last page"), ("Coffee", .mug, "CDB4FF", nil), ("You’ve got this", .heart, "FF8FAB", "you’ve got this"),
                            ("Pass", .star, "A8E6CF", "PASS"), ("Sleep after", .cloud, "FFE08A", "zzz"), ("Library", .mug, "FF8FAB", nil),
                            ("Final", .star, "000000", "FINAL"), ("Tiny win", .heart, "FFD51F", "win"), ("Done", .cloud, "A8E6CF", "DONE"),
                        ], tags: ["exam", "study", "시험"]),
                        tags: ["exam", "study", "countdown", "시험"], addedOn: base.addingTimeInterval(18 * day)),
            StickerPack(id: "app.seukku.pack.study-buddy", title: "Study Buddy", artistID: "mochi",
                        summary: "Little friends for long study nights.",
                        cover: StickerArt(shape: .heart, tint: "FF0099", word: "A+", background: "E8F0FF"),
                        price: Price(won: 1_900),
                        stickers: stickers("study-buddy", [
                            ("Buddy", .heart, "FF8FAB", "buddy"), ("Focus", .star, "0050EA", "FOCUS"), ("Break", .mug, "A8E6CF", nil),
                            ("Notes", .cloud, "CDB4FF", "notes"), ("Gold star", .star, "FFD51F", nil), ("Proud", .heart, "FF0099", "proud"),
                        ], tags: ["study"]),
                        tags: ["study", "공부"], addedOn: base.addingTimeInterval(4 * day)),
            StickerPack(id: "app.seukku.pack.run-club", title: "Run Club", artistID: "hana",
                        summary: "For your 5K goal: kilometres, sneakers and a finish line.",
                        cover: StickerArt(shape: .star, tint: "0050EA", word: "5K", background: "E8F0FF"),
                        price: Price(won: 1_500),
                        stickers: stickers("run-club", [
                            ("5K", .star, "0050EA", "5K"), ("Run", .heart, "FF0099", "RUN"), ("Rain run", .cloud, "A0C4FF", "rain run"),
                            ("PB", .star, "FFD51F", "PB"), ("Rest day", .mug, "A8E6CF", nil), ("Finish", .heart, "000000", "FINISH"),
                            ("Morning", .cloud, "FFE08A", "6 AM"), ("Streak", .star, "FF8FAB", "streak"),
                        ], tags: ["run", "running", "fitness", "달리기"]),
                        tags: ["run", "fitness", "goal"], addedOn: base.addingTimeInterval(12 * day)),
            StickerPack(id: "app.seukku.pack.cozy-desk", title: "Cozy Desk", artistID: "tteok",
                        summary: "Mugs, clouds and a slow Sunday. Free to start.",
                        cover: StickerArt(shape: .mug, tint: "FFD51F", word: nil, background: "FFE4F2"),
                        price: .free,
                        stickers: stickers("cozy-desk", [
                            ("Latte", .mug, "FFE08A", nil), ("Cloud", .cloud, "A0C4FF", nil), ("Slow day", .heart, "FF8FAB", "slow day"),
                            ("Tea", .mug, "A8E6CF", nil), ("Nap", .cloud, "CDB4FF", "nap"), ("Sunday", .star, "FFD51F", "SUN"),
                        ], price: 0, tags: ["cozy", "desk", "coffee"]),
                        tags: ["cozy", "desk", "coffee", "free"], addedOn: base.addingTimeInterval(9 * day)),
            StickerPack(id: "app.seukku.pack.bold-words", title: "Bold Words", artistID: "jun",
                        summary: "Black ink words that read from across the room.",
                        cover: StickerArt(shape: .cloud, tint: "000000", word: "YES", background: "FFD51F"),
                        price: Price(won: 1_500),
                        stickers: stickers("bold-words", [
                            ("Yes", .cloud, "000000", "YES"), ("Now", .star, "000000", "NOW"), ("Try", .heart, "000000", "TRY"),
                            ("Again", .cloud, "000000", "AGAIN"), ("Calm", .star, "000000", "CALM"), ("Mine", .heart, "000000", "MINE"),
                        ], tags: ["words", "ink"]),
                        tags: ["words", "ink", "black"], addedOn: base.addingTimeInterval(2 * day)),
        ]
        let ads = [
            ShopAd(id: "ad.exam-season", artistID: "mochi", packID: "app.seukku.pack.exam-season",
                   headline: "Exam Season", subline: "New pack by Mochi Studio\n12 stickers · ₩2,200", color: "0050EA",
                   starts: base, ends: base.addingTimeInterval(400 * day)),
            ShopAd(id: "ad.run-club", artistID: "hana", packID: "app.seukku.pack.run-club",
                   headline: "Run Club", subline: "Hana Draws · for your 5K goal\n8 stickers · ₩1,500", color: "FF0099",
                   starts: base, ends: base.addingTimeInterval(400 * day)),
        ]
        return ShopCatalog(artists: artists, packs: packs, ads: ads)
    }()
}

public extension ShopCatalog {
    /// Packs you earn by focusing, not by buying: one sticker per planned block (design/FOCUS_PLAN.md).
    /// Artists make them as a way to be discovered; the Shop links to their paid packs.
    static let focusPacks: [StickerPack] = {
        let added = Date(timeIntervalSince1970: 1_794_000_000)
        func pack(_ id: String, _ title: String, _ artist: String, _ summary: String, _ cover: StickerArt,
                  _ items: [(String, StarterSticker, String, String?)]) -> StickerPack {
            StickerPack(id: "app.seukku.focus.\(id)", title: title, artistID: artist, summary: summary, cover: cover, price: .free,
                        stickers: items.enumerated().map { i, it in
                            ShopSticker(id: "app.seukku.focus.\(id).\(i + 1)", name: it.0,
                                        art: StickerArt(shape: it.1, tint: it.2, word: it.3), price: .free, tags: ["focus"])
                        },
                        tags: ["focus"], addedOn: added)
        }
        return [
            // The Figma "Sticker kit" (v0.7 Make · Show · Swap): the stickers pop onto the sheet in this order.
            pack("slow-and-steady", "Slow & Steady", "hana", "12 stickers for a goal you chip away at. One per finished block.",
                 StickerArt(shape: .cloud, tint: "0050EA", word: "slow & steady", background: "F5F5F5"), [
                    ("Eyes", .cloud, "000000", "o o"), ("Slow and steady", .cloud, "0050EA", "still counts"),
                    ("Day 7", .heart, "FF0099", "DAY 7"), ("14", .star, "0050EA", "14"),
                    ("Week 2 done", .cloud, "FFFFFF", "week 2 done"), ("Streak flame", .heart, "FF6B00", "12"),
                    ("Hello, I'm a runner now", .cloud, "FF0000", "hello"), ("Leg day", .star, "FFD51F", "leg day"),
                    ("D-32", .star, "FFD51F", "D-32"), ("I love my run", .heart, "FF0000", "I ♥"),
                    ("Personal best", .cloud, "1F8F3A", "31:20"), ("Keep going 5K", .star, "000000", "5K"),
                 ]),
            pack("small-steps", "Small Steps", "hana", "8 stickers, one for each step.",
                 StickerArt(shape: .heart, tint: "0050EA", word: "1", background: "E8F0FF"), [
                    ("Step 1", .heart, "0050EA", "1"), ("Step 2", .star, "FFD51F", "2"), ("Step 3", .cloud, "A0C4FF", "3"),
                    ("Step 4", .heart, "FF0099", "4"), ("Step 5", .star, "A8E6CF", "5"), ("Step 6", .cloud, "CDB4FF", "6"),
                    ("Step 7", .heart, "FF8FAB", "7"), ("Finish", .star, "000000", "WIN"),
                 ]),
            pack("desk-friends", "Desk Friends", "tteok", "6 small friends for a short goal.",
                 StickerArt(shape: .mug, tint: "FFD51F", word: nil, background: "FFE4F2"), [
                    ("Mug", .mug, "FFE08A", nil), ("Cloud", .cloud, "A0C4FF", nil), ("Heart", .heart, "FF8FAB", nil),
                    ("Star", .star, "FFD51F", nil), ("Tea", .mug, "A8E6CF", nil), ("Nap", .cloud, "CDB4FF", "nap"),
                 ]),
            pack("bold-hours", "Bold Hours", "jun", "3 big words for a goal due today.",
                 StickerArt(shape: .cloud, tint: "000000", word: "NOW", background: "FFD51F"), [
                    ("Now", .cloud, "000000", "NOW"), ("Push", .star, "000000", "PUSH"), ("Done", .heart, "000000", "DONE"),
                 ]),
        ]
    }()
}
