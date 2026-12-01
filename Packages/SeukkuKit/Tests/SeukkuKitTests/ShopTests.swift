import Foundation
import Testing
@testable import SeukkuKit

@Suite struct ShopTests {
    let catalog = ShopCatalog.sample

    @Test func pricesReadInWon() {
        #expect(Price(won: 2_200).label == "₩2,200")
        #expect(Price(won: 500).label == "₩500")
        #expect(Price.free.label == "Free")
        #expect(Price(won: -3).isFree)
    }

    @Test func sampleCatalogHangsTogether() {
        for pack in catalog.packs {
            #expect(catalog.artist(pack.artistID) != nil, "pack \(pack.id) has no artist")
            #expect(!pack.stickers.isEmpty)
        }
        let ids = catalog.packs.map(\.id) + catalog.packs.flatMap(\.stickers).map(\.id)
        #expect(Set(ids).count == ids.count, "product IDs must be unique")
        #expect(catalog.packs(by: "mochi").map(\.title) == ["Exam Season", "Study Buddy"])   // newest first
    }

    @Test func searchFindsArtistsPacksAndStickers() {
        let r = catalog.search("  MOCHI ")
        #expect(r.artists.map(\.id) == ["mochi"])
        #expect(Set(r.packs.map(\.artistID)) == ["mochi"])

        #expect(catalog.search("5k").stickers.contains { $0.name == "5K" })
        #expect(catalog.search("시험").packs.map(\.title) == ["Exam Season"])          // Korean tag
        #expect(catalog.search("cafe").isEmpty)
        #expect(catalog.search("run hana").packs.map(\.title) == ["Run Club"])        // every word must match
        #expect(catalog.search("").isEmpty)
    }

    @Test func adsOnlyRunInTheirWindowAndForRealPacks() {
        let ad = catalog.ads[0]
        #expect(catalog.runningAds(at: ad.starts).contains(ad))
        #expect(catalog.runningAds(at: ad.ends).isEmpty)
        #expect(catalog.runningAds(at: ad.starts.addingTimeInterval(-1)).isEmpty)

        var broken = catalog
        broken.ads = [ShopAd(id: "x", artistID: "hana", packID: "app.seukku.pack.exam-season",   // not Hana's pack
                             headline: "", subline: "", color: "000000", starts: ad.starts, ends: ad.ends)]
        #expect(broken.runningAds(at: ad.starts).isEmpty)
    }

    @Test func owningAPackCoversItsStickersAndSinglesCountTowardIt() throws {
        let pack = try #require(catalog.pack("app.seukku.pack.exam-season"))
        var owned = ShopOwnership()
        #expect(!owned.owns(pack.stickers[0], in: catalog))
        #expect(owned.remainingPrice(of: pack) == Price(won: 2_200))

        owned.record(pack.stickers[0].id)
        owned.record(pack.stickers[1].id)
        #expect(owned.owns(pack.stickers[0], in: catalog))
        #expect(!owned.owns(pack.stickers[2], in: catalog))
        #expect(owned.remainingPrice(of: pack) == Price(won: 1_200))

        owned.record(pack.id)
        #expect(pack.stickers.allSatisfy { owned.owns($0, in: catalog) })
        #expect(owned.remainingPrice(of: pack) == .free)
        #expect(pack.singlesTotal == Price(won: 6_000))
    }

    @Test func ownershipRoundTrips() throws {
        var owned = ShopOwnership()
        owned.record("app.seukku.pack.run-club")
        let back = try JSONDecoder().decode(ShopOwnership.self, from: JSONEncoder().encode(owned))
        #expect(back == owned)
    }

    @Test func submissionsNeedTitleStickersAndAFairPrice() {
        var s = StickerSubmission(title: " ", stickerCount: 0, price: Price(won: 300))
        #expect(s.problems.contains(.noTitle) && s.problems.contains(.noStickers))
        let sentEmpty = s.submit(at: .now)
        #expect(!sentEmpty)

        s = StickerSubmission(title: "Night Owl", stickerCount: 1, price: Price(won: 300))
        #expect(s.problems == [.singlePriceTooLow])
        s = StickerSubmission(title: "Night Owl", stickerCount: 9, price: Price(won: 1_000))
        #expect(s.problems == [.packPriceTooLow])
        s = StickerSubmission(title: "Night Owl", stickerCount: 30, price: .free)
        #expect(s.problems == [.tooMany])
    }

    @Test func reviewFlow() {
        let sent = Date(timeIntervalSince1970: 1_000)
        var s = StickerSubmission(title: "Night Owl", stickerCount: 9, price: Price(won: 1_500))
        let first = s.submit(at: sent)
        #expect(first)
        #expect(s.status == .inReview(sentAt: sent))
        let again = s.submit(at: sent)
        #expect(!again)                                    // already waiting

        s.status = .needsChanges(reason: "2 stickers have a white box")
        #expect(s.status.canEdit)
        let resent = s.submit(at: sent)
        #expect(resent)                                    // resubmit after fixing

        s.status = .approved(on: sent)
        #expect(!s.status.canEdit && s.status.title == "Approved")
    }
}
