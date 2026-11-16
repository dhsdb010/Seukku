import SwiftUI
import SeukkuKit

// The Show page (Figma page "v0.7 Make · Show · Swap", P1–P3; design/STRATEGY.md §5).
// Friends only: no public feed, no likes, no counts. Friends react with a sticker.

private let newBlue = Color(hex: "0050EA")

// MARK: - P2 · Friends' shows

struct FriendsShowsView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var tab = 0
    @State private var composing = false

    private let columns = [GridItem(.flexible(), spacing: Grid.gutter, alignment: .top), GridItem(.flexible(), spacing: Grid.gutter, alignment: .top)]

    var body: some View {
        VStack(spacing: 0) {
            GridNavBar(title: "Friends") {
                NavIconButton(systemImage: "chevron.left", label: "Back") { dismiss() }
            } trailing: {
                NavigationLink(value: Route.closeFriends) {
                    Image(systemName: "person.badge.plus").font(.system(size: 20)).foregroundStyle(Theme.ink)
                        .frame(width: 44, height: 44)
                }
                .accessibilityLabel("Close friends")
            }
            Picker("Section", selection: $tab) {
                Text("Shows").tag(0)
                Text("Swaps").tag(1)
            }
            .pickerStyle(.segmented)
            .padding(.horizontal, Grid.margin)

            ScrollView {
                VStack(alignment: .leading, spacing: Theme.Space.s16) {
                    if tab == 0 {
                        if let note = cloudNote {
                            Label(note, systemImage: "icloud").font(.footnote).foregroundStyle(Theme.inkMuted)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        if !ShowFeed.hasShownToday(model.shows) { yourTurn }
                        if model.closeFriends.isEmpty { inviteCard }
                        LazyVGrid(columns: columns, spacing: Grid.gutter) {
                            ForEach(model.shows) { ShowCard(post: $0) }
                        }
                        Text("Friends only. No likes, no counts: react with a sticker.")
                            .font(.footnote).foregroundStyle(Theme.inkMuted)
                            .frame(maxWidth: .infinity)
                            .padding(.bottom, Theme.Space.s24)
                    } else {
                        swapsComingSoon
                    }
                }
                .padding(.horizontal, Grid.margin)
                .padding(.top, Theme.Space.s16)
            }
        }
        .background(Theme.studioBackground.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .navigationDestination(isPresented: $composing) { ShowComposerView() }
        .task { await model.refreshFromCloud() }
        .refreshable { await model.refreshFromCloud() }
    }

    /// Says honestly whether friends' shows can arrive.
    private var cloudNote: String? {
        switch model.cloudStatus {
        case .ready: return model.isSyncing ? "Getting friends' shows…" : nil
        case .off: return model.closeFriends.isEmpty ? nil : "Friends' shows arrive once iCloud sharing is switched on in this build."
        case .noAccount: return "Sign in to iCloud in Settings to see friends' shows and share yours."
        case .failed(let message): return "Couldn't reach iCloud: \(message) Pull down to try again."
        }
    }

    private var yourTurn: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("Your turn").font(.headline).foregroundStyle(.white)
                Text(model.closeFriends.isEmpty ? "Show today's Lock Screen" : "Show today's Lock Screen to \(model.closeFriends.count) friends")
                    .font(.footnote).foregroundStyle(.white.opacity(0.7))
            }
            Spacer()
            Button("Show") { composing = true }
                .font(.subheadline.weight(.semibold)).foregroundStyle(.white)
                .padding(.horizontal, 20).frame(minHeight: 36)
                .background(Capsule().fill(newBlue))
        }
        .padding(16)
        .background(RoundedRectangle(cornerRadius: Theme.Radius.md).fill(.black))
    }

    private var inviteCard: some View {
        VStack(alignment: .leading, spacing: Theme.Space.s8) {
            Text("No close friends yet").font(.headline).foregroundStyle(Theme.ink)
            Text("Shows are only for people you invite. Send a friend your link, and you'll see each other's Lock Screens here.")
                .font(.footnote).foregroundStyle(Theme.inkMuted).fixedSize(horizontal: false, vertical: true)
            NavigationLink(value: Route.closeFriends) {
                Label("Invite close friends", systemImage: "person.badge.plus")
                    .font(.subheadline.weight(.semibold))
            }
            .padding(.top, 4)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: Theme.Radius.md).fill(Theme.surface))
    }

    @AppStorage("swapName") private var swapName = ""
    @State private var receiving = false

    private var swapsComingSoon: some View {
        VStack(alignment: .leading, spacing: Theme.Space.s16) {
            VStack(alignment: .leading, spacing: Theme.Space.s8) {
                Text("Give and get stickers, face to face").font(.headline).foregroundStyle(Theme.ink)
                Text("Like NameDrop: hold the tops of your iPhones together. To give, open a sticker in your Sticker Book. To get one, tap Receive.")
                    .font(.footnote).foregroundStyle(Theme.inkMuted).fixedSize(horizontal: false, vertical: true)
            }
            CardStack {
                CardRow(title: "Your name", subtitle: "What friends see when you swap") {
                    TextField("A friend", text: $swapName).multilineTextAlignment(.trailing).frame(maxWidth: 140)
                }
            }
            PrimaryButton(title: "Receive a sticker", fill: newBlue) { receiving = true }
        }
        .fullScreenCover(isPresented: $receiving) { HoldNearView(role: .receiving) }
    }
}

/// One show in the grid: who, when, their Lock Screen and the sticker reactions.
private struct ShowCard: View {
    @Environment(AppModel.self) private var model
    var post: ShowPost
    private let reactions: [StarterSticker] = [.heart, .star, .cloud]

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Circle().fill(avatarColor).frame(width: 22, height: 22)
                    .overlay(Text(String(post.author.prefix(1))).font(.system(size: 10, weight: .bold)).foregroundStyle(.white))
                VStack(alignment: .leading, spacing: 0) {
                    Text(post.author).font(.footnote.weight(.semibold)).foregroundStyle(Theme.ink)
                    Text(post.date.formatted(.relative(presentation: .named))).font(.caption2).foregroundStyle(Theme.inkMuted)
                }
            }
            ShowThumb(post: post)
            if !post.caption.isEmpty {
                Text(post.caption).font(.caption).foregroundStyle(Theme.ink).lineLimit(2)
            }
            HStack(spacing: 6) {
                ForEach(reactions, id: \.self) { sticker in
                    let mine = post.reaction(from: "You") == sticker
                    Button { model.react(to: post.id, with: sticker) } label: {
                        StickerView(sticker, tint: StickerView.defaultTint(sticker))
                            .frame(width: 22, height: 22)
                            .padding(3)
                            .background(Circle().fill(mine ? newBlue.opacity(0.15) : .clear))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("React with \(sticker.rawValue)")
                    .accessibilityAddTraits(mine ? .isSelected : [])
                }
                Spacer(minLength: 0)
                // Who reacted, never how many.
                if let names = reactedNames { Text(names).font(.caption2).foregroundStyle(Theme.inkMuted).lineLimit(1) }
            }
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: Theme.Radius.md).fill(Theme.surface))
    }

    private var reactedNames: String? {
        let names = post.reactions.map(\.from)
        return names.isEmpty ? nil : names.joined(separator: ", ")
    }

    private var avatarColor: Color {
        post.isMine ? newBlue : Color(hex: post.tint ?? "6F6760")
    }
}

/// A show's Lock Screen: the saved image, or a simple tinted stand-in for sample friends.
struct ShowThumb: View {
    @Environment(AppModel.self) private var model
    var post: ShowPost

    var body: some View {
        Group {
            if let id = post.imageID, let image = model.showImage(id) {
                Image(uiImage: image).resizable().scaledToFit()
            } else {
                ZStack {
                    Color(hex: post.tint ?? "618CF2")
                    VStack(spacing: 2) {
                        Text("9:41").font(.numeral(30)).foregroundStyle(.white)
                        HStack(spacing: 6) {
                            StickerView(.heart, tint: Theme.accentPink).frame(width: 26, height: 26)
                            StickerView(.star, tint: Theme.butter).frame(width: 30, height: 30)
                        }
                        .padding(.top, 18)
                        StickerView(.cloud, tint: Theme.sky).frame(width: 30, height: 30)
                    }
                    .padding(.top, -40)
                }
                .aspectRatio(SafeZones.referenceSize.width / SafeZones.referenceSize.height, contentMode: .fit)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .accessibilityLabel("\(post.author)'s Lock Screen")
    }
}

// MARK: - P1 · Show composer

struct ShowComposerView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var caption = ""
    @State private var showsStickers = true
    @State private var storyCard: UIImage?
    @State private var shown = false
    @FocusState private var captionFocused: Bool

    var body: some View {
        VStack(spacing: 0) {
            GridNavBar(title: "Show") {
                NavIconButton(systemImage: "xmark", label: "Close") { dismiss() }
            }
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.Space.s12) {
                    Text("Your Lock Screen · today").swissLabel()
                    LockScreenView()
                        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.lg, style: .continuous))
                        .shadow(color: .black.opacity(0.18), radius: 20, y: 10)
                        .frame(maxWidth: 176)
                        .frame(maxWidth: .infinity)
                        .allowsHitTesting(false)
                        .accessibilityLabel("Your current Lock Screen")

                    VStack(alignment: .leading, spacing: 2) {
                        Text("Say something").font(.caption2).foregroundStyle(Theme.inkMuted)
                        TextField("exam week mood ✿", text: $caption)
                            .focused($captionFocused)
                            .onChange(of: caption) { _, v in if v.count > ShowPost.captionLimit { caption = String(v.prefix(ShowPost.captionLimit)) } }
                    }
                    .padding(.horizontal, 16).padding(.vertical, 10)
                    .background(RoundedRectangle(cornerRadius: 12).fill(Theme.surface))
                    .padding(.top, Theme.Space.s8)

                    CardStack {
                        CardRow(title: "Who sees it") {
                            Text(model.closeFriends.isEmpty ? "Close friends · none yet" : "Close friends (\(model.closeFriends.count))")
                                .font(.subheadline).foregroundStyle(Theme.inkMuted)
                        }
                        RowDivider()
                        CardRow(title: "Show the stickers I used", subtitle: "\(model.board.layers.count) on this Lock Screen") {
                            Toggle("", isOn: $showsStickers).labelsHidden().tint(newBlue)
                        }
                    }
                }
                .padding(.horizontal, Grid.margin)
                .padding(.top, Theme.Space.s8)
            }
            .scrollDismissesKeyboard(.interactively)

            VStack(spacing: Theme.Space.s8) {
                PrimaryButton(title: "Show to friends", fill: newBlue) {
                    model.postShow(caption: caption, showsStickers: showsStickers, image: model.renderLockScreen())
                    shown = true
                }
                .sensoryFeedback(.success, trigger: shown)
                Button("Save as story card") { storyCard = model.renderLockScreen() }
                    .font(.subheadline.weight(.semibold)).foregroundStyle(newBlue)
                    .frame(minHeight: 44)
            }
            .padding(.horizontal, Grid.margin)
            .padding(.bottom, Theme.Space.s8)
        }
        .background(Theme.studioBackground.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .navigationDestination(item: $storyCard) { image in StoryCardView(lockScreen: image, caption: caption) }
        .onChange(of: shown) { _, didShow in if didShow { dismiss() } }
    }
}

extension UIImage: @retroactive Identifiable {
    public var id: ObjectIdentifier { ObjectIdentifier(self) }
}

// MARK: - P3 · Story card

/// A 9:16 card for Stories, Messages or Photos. It only shows your Lock Screen and caption.
struct StoryCardView: View {
    @Environment(\.dismiss) private var dismiss
    var lockScreen: UIImage
    var caption: String

    var body: some View {
        let card = StoryCard(lockScreen: lockScreen, caption: caption)
        VStack(spacing: 0) {
            GridNavBar(title: "Story card", tint: .white) {
                NavIconButton(systemImage: "chevron.left", label: "Back", tint: .white) { dismiss() }
            }
            card
                .frame(maxWidth: 300)
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                .padding(.top, Theme.Space.s8)
            Spacer(minLength: Theme.Space.s16)
            if let image = render(card) {
                ShareLink(item: Image(uiImage: image), preview: SharePreview("Seukku story card", image: Image(uiImage: image))) {
                    Text("Share story card").font(.headline).foregroundStyle(.white)
                        .frame(maxWidth: .infinity, minHeight: 52)
                        .background(Capsule().fill(newBlue))
                }
                .padding(.horizontal, Grid.margin)
            }
            Text("Stories, Messages, Save Image and more. The card only shows your Lock Screen and caption.")
                .font(.footnote).foregroundStyle(.white.opacity(0.55)).multilineTextAlignment(.center)
                .padding(.horizontal, Grid.margin).padding(.top, Theme.Space.s12).padding(.bottom, Theme.Space.s16)
        }
        .background(Color(hex: "1A1A1A").ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
    }

    /// 1080 × 1920, the Stories size.
    @MainActor private func render(_ card: StoryCard) -> UIImage? {
        let renderer = ImageRenderer(content: card.frame(width: 360, height: 640))
        renderer.scale = 3
        return renderer.uiImage
    }
}

private struct StoryCard: View {
    var lockScreen: UIImage
    var caption: String

    var body: some View {
        GeometryReader { g in
            let k = g.size.width / 360
            ZStack(alignment: .topLeading) {
                newBlue
                if !caption.isEmpty {
                    Text(caption).font(.handwritten(30 * k)).foregroundStyle(.white)
                        .padding(.horizontal, 24 * k).padding(.top, 28 * k)
                }
                Image(uiImage: lockScreen).resizable().scaledToFit()
                    .frame(width: 230 * k)
                    .clipShape(RoundedRectangle(cornerRadius: 22 * k, style: .continuous))
                    .shadow(color: .black.opacity(0.3), radius: 18 * k, y: 12 * k)
                    .rotationEffect(.degrees(-4))
                    .position(x: g.size.width / 2, y: g.size.height * 0.52)
                StickerView(.heart, tint: Theme.accentPink).frame(width: 96 * k, height: 96 * k)
                    .rotationEffect(.degrees(-10)).position(x: 52 * k, y: g.size.height - 120 * k)
                StickerView(.star, tint: Theme.butter).frame(width: 90 * k, height: 90 * k)
                    .rotationEffect(.degrees(8)).position(x: g.size.width - 50 * k, y: g.size.height - 150 * k)
                Text("made with Seukku").font(.system(size: 14 * k, weight: .bold)).foregroundStyle(.white)
                    .position(x: 90 * k, y: g.size.height - 30 * k)
            }
        }
        .aspectRatio(9 / 16, contentMode: .fit)
    }
}
