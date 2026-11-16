import CoreImage.CIFilterBuiltins
import SwiftUI
import SeukkuKit

/// S1 · Close friends & invite (Figma page "v0.7 Make · Show · Swap").
/// Friends join only by your invite link, your QR code, or by holding iPhones together.
struct CloseFriendsView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @AppStorage("swapName") private var myName = ""
    @State private var showsQR = false
    @State private var addingNearby = false
    @State private var confirmBlock: Friend?

    private let newBlue = Color(hex: "0050EA")

    var body: some View {
        VStack(spacing: 0) {
            GridNavBar(title: "Close friends") {
                NavIconButton(systemImage: "chevron.left", label: "Back") { dismiss() }
            }
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.Space.s16) {
                    Text("Only people you invite can see your shows or swap stickers with you.")
                        .font(.subheadline).foregroundStyle(Theme.inkMuted)

                    rewardsCard

                    VStack(spacing: Theme.Space.s12) {
                        ShareLink(item: InviteLink.url(for: model.myCard),
                                  message: Text(InviteLink.message(for: model.myCard)),
                                  preview: SharePreview("Be my close friend on Seukku")) {
                            Text("Share invite link").font(.headline).foregroundStyle(.white)
                                .frame(maxWidth: .infinity, minHeight: 52)
                                .background(Capsule().fill(newBlue))
                        }
                        GhostButton(title: "Show my QR") { showsQR = true }
                        Button("Or hold your iPhones together") { addingNearby = true }
                            .font(.subheadline.weight(.semibold)).foregroundStyle(newBlue)
                            .frame(minHeight: 44)
                    }

                    CardStack {
                        CardRow(title: "Your name", subtitle: "What friends see. Your code: \(model.inviteCode)") {
                            TextField("A friend", text: $myName).multilineTextAlignment(.trailing).frame(maxWidth: 150)
                                .onChange(of: myName) { _, v in if v.count > FriendCard.nameLimit { myName = String(v.prefix(FriendCard.nameLimit)) } }
                        }
                    }

                    SectionLabel(text: "Friends · \(model.closeFriends.count) of \(FriendList.limit)")
                    if model.closeFriends.isEmpty {
                        Text("No one yet. Your first friend unlocks swapping.")
                            .font(.footnote).foregroundStyle(Theme.inkMuted)
                    } else {
                        CardStack {
                            ForEach(Array(model.closeFriends.enumerated()), id: \.element.id) { i, friend in
                                if i > 0 { RowDivider() }
                                friendRow(friend)
                            }
                        }
                    }
                    Text("Up to \(FriendList.limit) close friends. Remove or block anyone, any time.")
                        .font(.footnote).foregroundStyle(Theme.inkMuted)
                        .frame(maxWidth: .infinity).padding(.bottom, Theme.Space.s24)
                }
                .padding(.horizontal, Grid.margin)
                .padding(.top, Theme.Space.s8)
            }
        }
        .background(Theme.studioBackground.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .sheet(isPresented: $showsQR) { InviteQRView(card: model.myCard) }
        .fullScreenCover(isPresented: $addingNearby) { HoldNearView(role: .befriending(model.myCard)) }
        .confirmationDialog("Block \(confirmBlock?.name ?? "")?", isPresented: Binding(get: { confirmBlock != nil }, set: { if !$0 { confirmBlock = nil } }),
                            titleVisibility: .visible) {
            Button("Block", role: .destructive) { if let f = confirmBlock { model.blockFriend(f.id) }; confirmBlock = nil }
            Button("Cancel", role: .cancel) { confirmBlock = nil }
        } message: {
            Text("They're removed, and their invite links and nearby requests won't add them again.")
        }
    }

    private var rewardsCard: some View {
        VStack(alignment: .leading, spacing: Theme.Space.s8) {
            if let next = InviteRewards.next(friends: model.closeFriends.count) {
                Text("\(next.have) of \(next.need) friends joined").font(.footnote.weight(.semibold)).foregroundStyle(.white.opacity(0.7))
                Text("Invite \(next.need - next.have) more for \(next.reward)").font(.title3.bold()).foregroundStyle(.white)
                HStack(spacing: 8) {
                    ForEach(0..<next.need, id: \.self) { i in
                        Circle().fill(i < next.have ? Theme.accentPink : .clear)
                            .overlay(Circle().stroke(Theme.accentPink, lineWidth: 2))
                            .frame(width: 12, height: 12)
                    }
                }
                .padding(.top, 4)
            } else {
                Text("All invite rewards earned ✿").font(.title3.bold()).foregroundStyle(.white)
            }
            Text("3 friends → holo pack · 10 friends → a year of Seukku+").font(.caption).foregroundStyle(.white.opacity(0.55))
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 20).fill(.black))
        .accessibilityElement(children: .combine)
    }

    private func friendRow(_ friend: Friend) -> some View {
        HStack(spacing: 12) {
            Circle().fill(Theme.accentPink).frame(width: 36, height: 36)
                .overlay(Text(String(friend.name.prefix(1))).font(.subheadline.bold()).foregroundStyle(.white))
            VStack(alignment: .leading, spacing: 2) {
                Text(friend.name).font(.body.weight(.semibold)).foregroundStyle(Theme.ink)
                Text("\(friend.via == .nearby ? "Added face to face" : "Joined by link") · \(friend.addedOn.formatted(.dateTime.month(.abbreviated).day()))")
                    .font(.caption).foregroundStyle(Theme.inkMuted)
            }
            Spacer()
            Menu {
                Button("Remove", systemImage: "person.badge.minus") { model.removeFriend(friend.id) }
                Button("Block", systemImage: "hand.raised", role: .destructive) { confirmBlock = friend }
            } label: {
                Image(systemName: "ellipsis").frame(width: 44, height: 44).foregroundStyle(Theme.ink)
            }
            .accessibilityLabel("Options for \(friend.name)")
        }
        .padding(.horizontal, 16).padding(.vertical, 8)
    }
}

/// Your invite as a QR code. A friend scans it with the iPhone Camera, and Seukku opens and adds you.
struct InviteQRView: View {
    @Environment(\.dismiss) private var dismiss
    var card: FriendCard

    var body: some View {
        VStack(spacing: Theme.Space.s16) {
            Text("Scan to be my close friend").font(.title3.bold()).padding(.top, Theme.Space.s32)
            if let qr = Self.qr(InviteLink.url(for: card).absoluteString) {
                Image(uiImage: qr).interpolation(.none).resizable().scaledToFit()
                    .frame(width: 240, height: 240)
                    .padding(16).background(RoundedRectangle(cornerRadius: 20).fill(.white))
                    .accessibilityLabel("QR code for your invite link")
            }
            Text(card.name).font(.headline)
            Text("Code \(card.code)").font(.subheadline.monospaced()).foregroundStyle(Theme.inkMuted)
            Text("Your friend points their iPhone Camera at this. They need Seukku installed.")
                .font(.footnote).foregroundStyle(Theme.inkMuted).multilineTextAlignment(.center).padding(.horizontal, Grid.margin)
            Spacer()
            PrimaryButton(title: "Done") { dismiss() }.padding(.horizontal, Grid.margin).padding(.bottom, Theme.Space.s8)
        }
        .frame(maxWidth: .infinity)
        .background(Theme.studioBackground.ignoresSafeArea())
        .presentationDetents([.large])
    }

    static func qr(_ text: String) -> UIImage? {
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(text.utf8)
        filter.correctionLevel = "M"
        guard let image = filter.outputImage?.transformed(by: CGAffineTransform(scaleX: 10, y: 10)),
              let cg = CIContext().createCGImage(image, from: image.extent) else { return nil }
        return UIImage(cgImage: cg)
    }
}

/// Shown after opening someone's invite link, or after adding them face to face.
struct FriendAddedView: View {
    @Environment(AppModel.self) private var model
    var card: FriendCard
    var via: Friend.Via
    var close: () -> Void
    @State private var result: FriendList.AddResult?

    var body: some View {
        VStack(spacing: Theme.Space.s16) {
            Spacer()
            Circle().fill(Theme.accentPink).frame(width: 88, height: 88)
                .overlay(Text(String(card.name.prefix(1))).font(.largeTitle.bold()).foregroundStyle(.white))
            Text(title).font(.title2.bold()).multilineTextAlignment(.center)
            Text(detail).font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center)
                .padding(.horizontal, Grid.margin)
            Spacer()
            if via == .link, result == .added || result == .alreadyFriends || result == .updatedName {
                // A link only adds them on your side; sending yours back adds you on theirs.
                ShareLink(item: InviteLink.url(for: model.myCard), message: Text(InviteLink.message(for: model.myCard))) {
                    Text("Send \(card.name) your link").font(.headline).foregroundStyle(.white)
                        .frame(maxWidth: .infinity, minHeight: 52)
                        .background(Capsule().fill(Color(hex: "0050EA")))
                }
                .padding(.horizontal, Grid.margin)
            }
            Button("Done", action: close).font(.headline).frame(minHeight: 44).padding(.bottom, Theme.Space.s8)
        }
        .sensoryFeedback(.success, trigger: result)
        .onAppear { if result == nil { result = model.addFriend(card, via: via) } }
    }

    private var title: String {
        switch result {
        case .isYou: "That's your own link"
        case .blocked: "You blocked \(card.name)"
        case .full: "Your friend list is full"
        case .alreadyFriends, .updatedName: "\(card.name) is already a close friend"
        default: "\(card.name) is now a close friend ✿"
        }
    }

    private var detail: String {
        switch result {
        case .isYou: "Share it with a friend instead."
        case .blocked: "Unblock isn't available yet, so they weren't added."
        case .full: "You can have up to \(FriendList.limit). Remove someone to make room."
        default: via == .link ? "Send them your link too, so they can add you back." : "You've both been added."
        }
    }
}
