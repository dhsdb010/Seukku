import SwiftUI
import SeukkuKit

// 16–19 Sticker Shop (Figma "v0.5 MTA": 16 Sticker Shop, 17 Artist page, 18 Pack detail, 19 Sell your stickers).

// MARK: - Pieces

extension Font {
    /// Sticker display words (Archivo Black per the locked font table; system Black until the font is bundled).
    static func stickerDisplay(_ size: CGFloat) -> Font {
        UIFont(name: "ArchivoBlack-Regular", size: size) != nil ? .custom("ArchivoBlack-Regular", size: size) : .system(size: size, weight: .black)
    }
}

/// A shop sticker drawn from its `StickerArt`: tile, starter shape, optional display word.
struct StickerArtView: View {
    var art: StickerArt
    var cornerRadius: CGFloat = 14
    var showsBackground = true

    var body: some View {
        GeometryReader { g in
            let side = min(g.size.width, g.size.height)
            ZStack {
                if showsBackground { RoundedRectangle(cornerRadius: cornerRadius).fill(Color(hex: art.background)) }
                StickerView(art.shape, tint: Theme.tint(art.tint))
                    .frame(width: side * 0.66, height: side * 0.66)
                if let word = art.word {
                    Text(word)
                        .font(.stickerDisplay(side * (word.count > 6 ? 0.09 : 0.14)))
                        .foregroundStyle(Self.isDark(art.tint) ? .white : .black)
                        .multilineTextAlignment(.center)
                        .lineLimit(2).minimumScaleFactor(0.5)
                        .frame(width: side * 0.5)
                }
            }
            .frame(width: g.size.width, height: g.size.height)
        }
        .accessibilityHidden(true)
    }

    /// White words on dark tints, black on light ones.
    static func isDark(_ tint: String) -> Bool {
        guard tint.count == 6, let v = Int(tint, radix: 16) else { return false }
        let r = Double((v >> 16) & 0xFF), g = Double((v >> 8) & 0xFF), b = Double(v & 0xFF)
        return (0.299 * r + 0.587 * g + 0.114 * b) < 150
    }
}

struct PackCard: View {
    var pack: StickerPack
    var artist: Artist?
    var priceText: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            StickerArtView(art: pack.cover).aspectRatio(140 / 120, contentMode: .fit).padding(.bottom, 4)
            Text(pack.title).font(.system(size: 16, weight: .semibold)).foregroundStyle(MTA.ink).lineLimit(1)
            Text(artist.map { "\($0.name) · \(pack.stickers.count)" } ?? "\(pack.stickers.count) stickers")
                .font(.system(size: 14)).foregroundStyle(MTA.inkSoft).lineLimit(1)
            Text(priceText).font(.system(size: 14, weight: .bold)).foregroundStyle(MTA.newBlue)
        }
        .padding(10)
        .background(RoundedRectangle(cornerRadius: MTA.cardRadius).fill(.white))
        .accessibilityElement(children: .combine)
    }
}

struct StickerTile: View {
    var sticker: ShopSticker
    var priceText: String
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            StickerArtView(art: sticker.art).aspectRatio(88 / 80, contentMode: .fit)
            Text(priceText).font(.system(size: 13, weight: .bold)).foregroundStyle(MTA.ink)
        }
        .padding(8)
        .background(RoundedRectangle(cornerRadius: MTA.cardRadius).fill(.white))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(sticker.name), \(priceText)")
    }
}

private struct ArtistAvatar: View {
    var artist: Artist
    var size: CGFloat
    var body: some View {
        RouteBullet(letter: artist.initial, color: Color(hex: artist.color), size: size,
                    foreground: StickerArtView.isDark(artist.color) ? .white : .black)
    }
}

private extension AppModel {
    func priceText(_ pack: StickerPack) -> String {
        owned.owns(pack) ? "Owned" : owned.remainingPrice(of: pack).label
    }
    func priceText(_ sticker: ShopSticker) -> String {
        owned.owns(sticker, in: shop) ? "Owned" : sticker.price.label
    }
}

private let testModeNote = "Test purchase: no charge in this build."

// MARK: - 16 Shop

struct ShopHomeView: View {
    @Environment(AppModel.self) private var model
    @State private var query = ""
    @State private var showPurchases = false
    @State private var showSell = false
    @FocusState private var searching: Bool

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Text("Shop").font(.system(size: 30, weight: .bold)).accessibilityAddTraits(.isHeader)
                    Spacer()
                    Button { showPurchases = true } label: {
                        Image(systemName: "bag").font(.system(size: 20)).frame(width: 44, height: 44).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .padding(.trailing, -11)
                    .accessibilityLabel("Your purchases")
                }
                .foregroundStyle(MTA.ink)

                searchField.padding(.top, 10)

                if query.trimmingCharacters(in: .whitespaces).isEmpty {
                    browse
                } else {
                    ShopSearchResults(results: model.shop.search(query), query: query)
                        .padding(.top, 20)
                }
            }
            .padding(.horizontal, MTA.margin)
            .padding(.bottom, 24)
        }
        .scrollDismissesKeyboard(.immediately)
        .background(MTA.offWhite.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showPurchases) { PurchasesSheet().presentationDetents([.medium, .large]) }
        .navigationDestination(isPresented: $showSell) { SellStickersView() }
    }

    private var searchField: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass").foregroundStyle(MTA.inkSoft)
            TextField("Search stickers, packs, artists", text: $query)
                .font(.system(size: 16))
                .focused($searching)
                .submitLabel(.search)
                .autocorrectionDisabled()
            if !query.isEmpty {
                Button { query = "" } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(MTA.inkSoft) }
                    .buttonStyle(.plain).accessibilityLabel("Clear search")
            }
        }
        .padding(.horizontal, 16)
        .frame(height: 44)
        .background(Capsule().fill(.white))
    }

    @ViewBuilder private var browse: some View {
        let ads = model.shop.runningAds(at: .now)
        if !ads.isEmpty {
            TabView {
                ForEach(ads) { ad in
                    if let pack = model.shop.pack(ad.packID) {
                        NavigationLink { PackDetailView(pack: pack) } label: { AdBanner(ad: ad, pack: pack) }
                            .buttonStyle(.plain)
                    }
                }
            }
            .tabViewStyle(.page(indexDisplayMode: ads.count > 1 ? .always : .never))
            .frame(height: 168)
            .clipShape(RoundedRectangle(cornerRadius: MTA.cardRadius))
            .padding(.top, 16)
        }

        Text("Packs").mtaLabel().padding(.top, 24)
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(alignment: .top, spacing: MTA.gutter) {
                ForEach(model.shop.newestPacks) { pack in
                    NavigationLink { PackDetailView(pack: pack) } label: {
                        PackCard(pack: pack, artist: model.shop.artist(pack.artistID), priceText: model.priceText(pack))
                            .frame(width: 160)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, MTA.margin)
        }
        .padding(.horizontal, -MTA.margin)
        .padding(.top, 8)

        Text("Artists").mtaLabel().padding(.top, 24)
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(alignment: .top, spacing: 22) {
                ForEach(model.shop.artists) { artist in
                    NavigationLink { ArtistPageView(artist: artist) } label: {
                        VStack(spacing: 6) {
                            ArtistAvatar(artist: artist, size: 64)
                            Text(artist.name).font(.system(size: 12, weight: .medium)).foregroundStyle(MTA.ink)
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, MTA.margin)
        }
        .padding(.horizontal, -MTA.margin)
        .padding(.top, 8)

        Button { showSell = true } label: {
            HStack {
                Text("Draw stickers? Sell them here").font(.system(size: 15, weight: .semibold))
                Spacer()
                Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold))
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 22)
            .frame(height: 56)
            .background(Capsule().fill(MTA.ink))
        }
        .buttonStyle(.plain)
        .padding(.top, 28)
    }
}

/// The artist's paid banner on Shop home.
struct AdBanner: View {
    var ad: ShopAd
    var pack: StickerPack

    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Ad · from the artist").mtaLabel(.white)
                Text(ad.headline).font(.system(size: 26, weight: .bold)).lineLimit(1).minimumScaleFactor(0.7)
                Text(ad.subline).font(.system(size: 14)).lineLimit(2).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 6)
                Text("See pack").font(.system(size: 14, weight: .semibold)).foregroundStyle(MTA.ink)
                    .padding(.horizontal, 16).frame(height: 36).background(Capsule().fill(.white))
            }
            .foregroundStyle(.white)
            Spacer(minLength: 8)
            StickerArtView(art: pack.cover, showsBackground: false).frame(width: 120, height: 120)
        }
        .padding(18)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Color(hex: ad.color))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Ad from the artist. \(ad.headline). \(ad.subline.replacingOccurrences(of: "\n", with: ", "))")
        .accessibilityAddTraits(.isButton)
    }
}

struct ShopSearchResults: View {
    @Environment(AppModel.self) private var model
    var results: ShopCatalog.SearchResults
    var query: String

    var body: some View {
        if results.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
                Text("Nothing for “\(query)”").font(.system(size: 18, weight: .bold))
                Text("Try a word on the sticker, a pack name or an artist.").font(.system(size: 14)).foregroundStyle(MTA.inkSoft)
            }
            .padding(.top, 8)
        } else {
            VStack(alignment: .leading, spacing: 0) {
                if !results.artists.isEmpty {
                    Text("Artists").mtaLabel()
                    MTAListCard {
                        ForEach(Array(results.artists.enumerated()), id: \.element.id) { i, artist in
                            NavigationLink { ArtistPageView(artist: artist) } label: {
                                HStack(spacing: 12) {
                                    ArtistAvatar(artist: artist, size: 28)
                                    VStack(alignment: .leading, spacing: 1) {
                                        Text(artist.name).font(.system(size: 16, weight: .semibold))
                                        Text("\(artist.handle) · \(model.shop.packs(by: artist.id).count) packs").font(.system(size: 14)).foregroundStyle(MTA.inkSoft)
                                    }
                                    Spacer()
                                    Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(MTA.inkSoft)
                                }
                                .foregroundStyle(MTA.ink)
                                .padding(.horizontal, 18).frame(minHeight: 56)
                                .overlay(alignment: .top) { if i > 0 { Rectangle().fill(MTA.divider).frame(height: 1).padding(.horizontal, 16) } }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.top, 8).padding(.bottom, 24)
                }
                if !results.packs.isEmpty {
                    Text("Packs").mtaLabel()
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: MTA.gutter), GridItem(.flexible())], spacing: MTA.gutter) {
                        ForEach(results.packs) { pack in
                            NavigationLink { PackDetailView(pack: pack) } label: {
                                PackCard(pack: pack, artist: model.shop.artist(pack.artistID), priceText: model.priceText(pack))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.top, 8).padding(.bottom, 24)
                }
                if !results.stickers.isEmpty {
                    Text("Stickers").mtaLabel()
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: MTA.gutter), count: 3), spacing: MTA.gutter) {
                        ForEach(results.stickers) { sticker in
                            if let pack = model.shop.pack(containing: sticker.id) {
                                NavigationLink { PackDetailView(pack: pack) } label: {
                                    StickerTile(sticker: sticker, priceText: model.priceText(sticker))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    .padding(.top, 8)
                }
            }
        }
    }
}

struct PurchasesSheet: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        let packs = model.shop.packs.filter { model.owned.owns($0) }
        let singles = model.shop.packs.flatMap(\.stickers).filter { model.owned.productIDs.contains($0.id) }
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Your purchases").font(.system(size: 22, weight: .bold))
                if packs.isEmpty && singles.isEmpty {
                    Text("Nothing yet. Packs and stickers you buy go straight to your Sticker Book.")
                        .font(.system(size: 14)).foregroundStyle(MTA.inkSoft)
                }
                if !packs.isEmpty {
                    Text("Packs").mtaLabel()
                    ForEach(packs) { p in
                        HStack(spacing: 12) {
                            StickerArtView(art: p.cover, cornerRadius: 10).frame(width: 44, height: 44)
                            VStack(alignment: .leading) {
                                Text(p.title).font(.system(size: 16, weight: .semibold))
                                Text("\(p.stickers.count) stickers · \(model.shop.artist(p.artistID)?.name ?? "")").font(.system(size: 14)).foregroundStyle(MTA.inkSoft)
                            }
                        }
                    }
                }
                if !singles.isEmpty {
                    Text("Single stickers · \(singles.count)").mtaLabel()
                }
                Text("\(testModeNote) Restoring purchases arrives with App Store payments.")
                    .font(.system(size: 12)).foregroundStyle(MTA.inkSoft)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(MTA.margin)
        }
    }
}

// MARK: - 17 Artist page

struct ArtistPageView: View {
    @Environment(AppModel.self) private var model
    var artist: Artist
    @State private var tab = Tab.packs
    enum Tab { case packs, stickers }

    var body: some View {
        let packs = model.shop.packs(by: artist.id)
        let following = model.followedArtists.contains(artist.id)
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .top, spacing: 16) {
                    ArtistAvatar(artist: artist, size: 88)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(artist.name).font(.system(size: 30, weight: .bold)).lineLimit(1).minimumScaleFactor(0.6)
                            .accessibilityAddTraits(.isHeader)
                        Text("\(artist.handle) · \(artist.city)").font(.system(size: 14)).foregroundStyle(MTA.inkSoft)
                        Button { model.toggleFollow(artist) } label: {
                            Text(following ? "Following" : "Follow").font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(following ? MTA.ink : .white)
                                .padding(.horizontal, 18).frame(height: 32)
                                .background(Capsule().fill(following ? Color.white : MTA.newBlue))
                        }
                        .buttonStyle(.plain)
                        .padding(.top, 4)
                    }
                }
                .foregroundStyle(MTA.ink)

                Text(artist.bio).font(.system(size: 14)).foregroundStyle(MTA.inkSoft).padding(.top, 14)

                HStack(spacing: MTA.gutter) {
                    stat("\(packs.count)", "Packs")
                    stat("\(packs.reduce(0) { $0 + $1.stickers.count })", "Stickers")
                    stat(followerText(artist.followers + (following ? 1 : 0)), "Followers")
                }
                .padding(.top, 16)

                HStack(spacing: 8) {
                    tabButton("Packs", .packs)
                    tabButton("Stickers", .stickers)
                }
                .padding(.top, 20)

                Group {
                    if tab == .packs {
                        LazyVGrid(columns: [GridItem(.flexible(), spacing: MTA.gutter), GridItem(.flexible())], spacing: MTA.gutter) {
                            ForEach(packs) { pack in
                                NavigationLink { PackDetailView(pack: pack) } label: {
                                    PackCard(pack: pack, artist: nil, priceText: model.priceText(pack))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    } else {
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: MTA.gutter), count: 3), spacing: MTA.gutter) {
                            ForEach(packs) { pack in
                                ForEach(pack.stickers) { sticker in
                                    NavigationLink { PackDetailView(pack: pack) } label: {
                                        StickerTile(sticker: sticker, priceText: model.priceText(sticker))
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }
                }
                .padding(.top, 14)
            }
            .padding(.horizontal, MTA.margin)
            .padding(.bottom, 24)
        }
        .background(MTA.offWhite.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
    }

    private func stat(_ value: String, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value).font(.system(size: 30, weight: .bold)).lineLimit(1).minimumScaleFactor(0.6)
            Text(label).mtaLabel(.white)
        }
        .foregroundStyle(.white)
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: MTA.cardRadius).fill(MTA.ink))
        .accessibilityElement(children: .combine)
    }

    private func tabButton(_ title: String, _ value: Tab) -> some View {
        Button { tab = value } label: {
            Text(title).font(.system(size: 14, weight: .semibold))
                .foregroundStyle(tab == value ? .white : MTA.ink)
                .padding(.horizontal, 14).frame(height: 32)
                .background(Capsule().fill(tab == value ? MTA.ink : .white))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(tab == value ? .isSelected : [])
    }

    private func followerText(_ n: Int) -> String {
        n >= 1000 ? String(format: "%.1fK", Double(n) / 1000) : "\(n)"
    }
}

// MARK: - 18 Pack detail

struct PackDetailView: View {
    @Environment(AppModel.self) private var model
    var pack: StickerPack
    @State private var single: ShopSticker?
    @State private var buying = false
    @State private var error: String?
    @State private var justBought = 0

    var body: some View {
        let artist = model.shop.artist(pack.artistID)
        let ownsPack = model.owned.owns(pack)
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                StickerArtView(art: pack.cover, cornerRadius: MTA.cardRadius).frame(height: 220)

                Text(pack.title).font(.system(size: 30, weight: .bold)).padding(.top, 16)
                    .accessibilityAddTraits(.isHeader)
                if let artist {
                    NavigationLink { ArtistPageView(artist: artist) } label: {
                        HStack(spacing: 8) {
                            ArtistAvatar(artist: artist, size: 24)
                            Text(artist.name).font(.system(size: 16, weight: .semibold))
                            Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold)).foregroundStyle(MTA.inkSoft)
                        }
                        .foregroundStyle(MTA.ink)
                        .frame(minHeight: 44)
                    }
                    .buttonStyle(.plain)
                }
                Text(pack.summary).font(.system(size: 14)).foregroundStyle(MTA.inkSoft)

                Text(ownsPack ? "\(pack.stickers.count) stickers · in your Sticker Book" : "\(pack.stickers.count) stickers · tap one to buy it alone")
                    .mtaLabel().padding(.top, 20)
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: MTA.gutter), count: 3), spacing: MTA.gutter) {
                    ForEach(pack.stickers) { sticker in
                        let owned = model.owned.owns(sticker, in: model.shop)
                        Button { if !owned { single = sticker } } label: {
                            StickerTile(sticker: sticker, priceText: model.priceText(sticker))
                        }
                        .buttonStyle(.plain)
                        .disabled(owned || buying)
                    }
                }
                .padding(.top, 8)
            }
            .foregroundStyle(MTA.ink)
            .padding(.horizontal, MTA.margin)
            .padding(.bottom, 24)
        }
        .background(MTA.offWhite.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                ShareLink(item: "“\(pack.title)” by \(artist?.name ?? "an artist") on Seukku") {
                    Text("Share").font(.system(size: 16, weight: .medium)).foregroundStyle(MTA.newBlue)
                }
            }
        }
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 8) {
                MTAPrimaryButton(title: buyTitle, action: { Task { await buy { try await model.buy(pack) } } })
                    .disabled(ownsPack || buying)
                Text(error ?? (ownsPack ? "Find them in your Sticker Book and in Studio → Stickers." : testModeNote))
                    .font(.system(size: 12)).foregroundStyle(error == nil ? MTA.inkSoft : MTA.red)
            }
            .padding(.horizontal, MTA.margin)
            .padding(.top, 8)
            .background(MTA.offWhite)
        }
        .confirmationDialog(single.map { "Buy “\($0.name)” for \($0.price.label)?" } ?? "", isPresented: Binding(get: { single != nil }, set: { if !$0 { single = nil } }), titleVisibility: .visible) {
            if let s = single {
                Button("Buy for \(s.price.label)") { Task { await buy { try await model.buy(s) } } }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text(testModeNote)
        }
        .sensoryFeedback(.success, trigger: justBought)
    }

    private var buyTitle: String {
        if buying { return "Buying…" }
        if model.owned.owns(pack) { return "Owned" }
        let price = model.owned.remainingPrice(of: pack)
        return price.isFree ? "Get free pack" : "Buy pack · \(price.label)"
    }

    private func buy(_ action: () async throws -> Void) async {
        buying = true; error = nil
        defer { buying = false }
        do { try await action(); justBought += 1 } catch { self.error = error.localizedDescription }
    }
}

// MARK: - 19 Sell your stickers (artist uploads; Seukku reviews before they go on sale)

struct SellStickersView: View {
    @Environment(AppModel.self) private var model
    @State private var editing: StickerSubmission?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Text("Sell your stickers").font(.system(size: 30, weight: .bold)).accessibilityAddTraits(.isHeader)
                Text("Coming soon").font(.system(size: 11, weight: .bold)).padding(.horizontal, 10).frame(height: 22)
                    .background(Capsule().fill(MTA.yellow)).padding(.top, 8)

                MTAListCard {
                    step("1", MTA.newBlue, "Upload PNGs", "Transparent, at least 660 px", divider: false)
                    step("2", MTA.pink, "Name and price", "Single \(StickerSubmission.minSingle.label)+, pack \(StickerSubmission.minPack.label)+", divider: true)
                    step("3", MTA.yellow, "Seukku reviews it", "2–3 days · rights and quality check", divider: true, letter: MTA.ink)
                }
                .padding(.top, 18)

                Text("Your submissions").mtaLabel().padding(.top, 24)
                if model.submissions.isEmpty {
                    Text("None yet. Your first pack shows up here while it's in review.")
                        .font(.system(size: 14)).foregroundStyle(MTA.inkSoft).padding(.top, 8)
                } else {
                    MTAListCard {
                        ForEach(Array(model.submissions.enumerated()), id: \.element.id) { i, s in
                            Button { if s.status.canEdit { editing = s } } label: {
                                HStack(spacing: 12) {
                                    VStack(alignment: .leading, spacing: 1) {
                                        Text(s.title).font(.system(size: 16, weight: .semibold))
                                        Text(subtitle(s)).font(.system(size: 14)).foregroundStyle(MTA.inkSoft).lineLimit(1)
                                    }
                                    Spacer(minLength: 8)
                                    statusPill(s.status)
                                }
                                .foregroundStyle(MTA.ink)
                                .padding(.horizontal, 18).frame(minHeight: 56)
                                .overlay(alignment: .top) { if i > 0 { Rectangle().fill(MTA.divider).frame(height: 1).padding(.horizontal, 16) } }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.top, 8)
                }

                Text("Artists keep 70% of each sale. Original art only. Seukku can take down a sticker that breaks the rules. Review isn't connected in this build, so submissions wait here.")
                    .font(.system(size: 13)).foregroundStyle(MTA.inkSoft).padding(.top, 18)
            }
            .foregroundStyle(MTA.ink)
            .padding(.horizontal, MTA.margin)
            .padding(.bottom, 24)
        }
        .background(MTA.offWhite.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom) {
            MTAPrimaryButton(title: "Upload stickers") {
                editing = StickerSubmission(title: "", stickerCount: 0, price: StickerSubmission.minPack)
            }
            .padding(.horizontal, MTA.margin).padding(.vertical, 8)
            .background(MTA.offWhite)
        }
        .sheet(item: $editing) { s in SubmissionForm(submission: s) }
    }

    private func step(_ n: String, _ color: Color, _ title: String, _ sub: String, divider: Bool, letter: Color = .white) -> some View {
        HStack(spacing: 12) {
            RouteBullet(letter: n, color: color, foreground: letter)
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(.system(size: 16, weight: .semibold))
                Text(sub).font(.system(size: 14)).foregroundStyle(MTA.inkSoft)
            }
            Spacer()
        }
        .padding(.horizontal, 18).frame(minHeight: 56)
        .overlay(alignment: .top) { if divider { Rectangle().fill(MTA.divider).frame(height: 1).padding(.horizontal, 16) } }
        .accessibilityElement(children: .combine)
    }

    private func subtitle(_ s: StickerSubmission) -> String {
        let count = s.stickerCount == 1 ? "1 sticker" : "\(s.stickerCount) stickers"
        switch s.status {
        case .draft: return "\(count) · draft, tap to finish"
        case .inReview(let at): return "\(count) · sent \(at.formatted(.dateTime.month(.abbreviated).day()))"
        case .approved: return "\(count) · on sale"
        case .needsChanges(let why): return why
        case .rejected(let why): return why
        }
    }

    private func statusPill(_ status: StickerSubmission.Status) -> some View {
        let (bg, fg): (Color, Color) = switch status {
        case .draft: (Color(hex: "E5E5E5"), MTA.ink)
        case .inReview: (MTA.yellow, MTA.ink)
        case .approved: (Color(hex: "00A651"), .white)
        case .needsChanges, .rejected: (MTA.red, .white)
        }
        return Text(status.title).font(.system(size: 12, weight: .bold)).foregroundStyle(fg)
            .padding(.horizontal, 10).frame(height: 24).background(Capsule().fill(bg))
    }
}

/// Make a submission from stickers in your Sticker Book (real PNG upload comes with the artist backend).
struct SubmissionForm: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State var submission: StickerSubmission
    @State private var picked: Set<UUID> = []
    @State private var tried = false
    private let prices = [0, 500, 1_000, 1_500, 1_900, 2_200, 3_000].map { Price(won: $0) }

    var body: some View {
        NavigationStack {
            Form {
                Section("Name") {
                    TextField("Pack name", text: $submission.title)
                }
                Section {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 4), spacing: 10) {
                        ForEach(model.stickers) { st in
                            let on = picked.contains(st.id)
                            Button {
                                if on { picked.remove(st.id) } else { picked.insert(st.id) }
                                submission.stickerCount = picked.count
                            } label: {
                                StickerView(st.shape, tint: Theme.tint(st.tint)).padding(8)
                                    .background(RoundedRectangle(cornerRadius: 12).fill(on ? MTA.newBlue.opacity(0.15) : Color.clear))
                                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(on ? MTA.newBlue : .clear, lineWidth: 2))
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(st.prompt)
                            .accessibilityAddTraits(on ? .isSelected : [])
                        }
                    }
                    .padding(.vertical, 4)
                } header: {
                    Text("Stickers · \(picked.count) picked")
                } footer: {
                    Text("Only send art you drew yourself.")
                }
                Section("Price") {
                    Picker("Price", selection: $submission.price) {
                        ForEach(prices, id: \.self) { Text($0.label).tag($0) }
                    }
                }
                if tried, let problem = submission.problems.first {
                    Section { Text(message(problem)).foregroundStyle(MTA.red) }
                }
            }
            .navigationTitle("New submission")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Save draft") { model.saveSubmission(submission, send: false); dismiss() }
                        .disabled(submission.title.trimmingCharacters(in: .whitespaces).isEmpty)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Send for review") {
                        tried = true
                        guard submission.problems.isEmpty else { return }
                        model.saveSubmission(submission, send: true)
                        dismiss()
                    }
                    .fontWeight(.semibold)
                }
            }
        }
    }

    private func message(_ p: StickerSubmission.Problem) -> String {
        switch p {
        case .noTitle: "Give the pack a name."
        case .noStickers: "Pick at least one sticker."
        case .tooMany: "A pack can have up to \(StickerSubmission.maxStickers) stickers."
        case .singlePriceTooLow: "A single sticker is at least \(StickerSubmission.minSingle.label), or free."
        case .packPriceTooLow: "A pack is at least \(StickerSubmission.minPack.label), or free."
        }
    }
}
