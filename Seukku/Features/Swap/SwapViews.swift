import SwiftUI
import SeukkuKit

// Swap with friends (Figma page "v0.7 Make · Show · Swap", S2–S4): a sticker pass like a Wallet pass,
// then hold your iPhones top to top, like NameDrop, to give a copy.

private let newBlue = Color(hex: "0050EA")

// MARK: - S2 · Sticker pass

struct StickerPassView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    var sticker: CollectedSticker
    @State private var giving = false

    var body: some View {
        VStack(spacing: Theme.Space.s16) {
            GridNavBar(title: "", tint: .white) {
                NavIconButton(systemImage: "chevron.left", label: "Back", tint: .white) { dismiss() }
            }
            StickerPass(title: title, art: art, madeOn: sticker.date, by: sticker.fromName ?? "you",
                        footer: "Hold near a friend's iPhone to give a copy")
                .padding(.horizontal, Grid.margin)
            Spacer(minLength: 0)
            VStack(spacing: Theme.Space.s12) {
                PrimaryButton(title: "Give to a friend", fill: newBlue) { giving = true }
                GhostButton(title: "Place on Lock Screen", onDark: true) {
                    model.addLayer(sticker.imageID.map { .collected(stickerID: $0) } ?? .starter(sticker.shape, tint: sticker.tint), width: 0.27)
                    model.publishToWidgets()
                    dismiss()
                }
                Text("A gift is a copy. Yours stays in your Sticker Book.")
                    .font(.footnote).foregroundStyle(.white.opacity(0.55))
            }
            .padding(.horizontal, Grid.margin)
            .padding(.bottom, Theme.Space.s8)
        }
        .background(Color(hex: "111111").ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .fullScreenCover(isPresented: $giving) { HoldNearView(role: .giving(model.gift(from: sticker))) }
    }

    private var title: String {
        let p = sticker.prompt
        return p.prefix(1).uppercased() + p.dropFirst()
    }

    @ViewBuilder private var art: some View {
        if let id = sticker.imageID, let image = model.stickerImage(id) {
            Image(uiImage: image).resizable().scaledToFit()
        } else {
            StickerView(sticker.shape, tint: Theme.tint(sticker.tint))
        }
    }
}

/// The black pass card (S2/S4).
struct StickerPass<Art: View>: View {
    var title: String
    var art: Art
    var madeOn: Date
    var by: String
    var footer: String?
    var stamp: String? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("SEUKKU STICKER").font(.caption2.weight(.bold)).tracking(0.8).foregroundStyle(.white.opacity(0.7))
            Text(title).font(.title2.bold()).foregroundStyle(.white).lineLimit(1).padding(.top, 4)
            ZStack {
                Circle().fill(newBlue.opacity(0.35)).frame(width: 220, height: 220)
                art.frame(width: 200, height: 200).rotationEffect(.degrees(-5))
                if let stamp {
                    Text(stamp).font(.handwritten(18)).foregroundStyle(Theme.accentPink)
                        .padding(.horizontal, 12).padding(.vertical, 4)
                        .background(Capsule().fill(.white)).rotationEffect(.degrees(6))
                        .offset(x: 70, y: 40)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, Theme.Space.s16)
            Rectangle().fill(.white.opacity(0.2)).frame(height: 1)
            HStack(alignment: .top) {
                field("MADE", madeOn.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated)))
                Spacer()
                field("BY", by)
                Spacer()
            }
            .padding(.top, Theme.Space.s12)
            if let footer {
                Label(footer, systemImage: "iphone.gen3.radiowaves.left.and.right")
                    .font(.footnote.weight(.medium)).foregroundStyle(.white)
                    .frame(maxWidth: .infinity).padding(.top, Theme.Space.s16)
            }
        }
        .padding(20)
        .background(RoundedRectangle(cornerRadius: 24, style: .continuous).fill(.black))
        .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).stroke(.white.opacity(0.18)))
        .accessibilityElement(children: .combine)
    }

    private func field(_ k: String, _ v: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(k).font(.caption2.weight(.bold)).foregroundStyle(.white.opacity(0.7))
            Text(v).font(.subheadline.weight(.semibold)).foregroundStyle(.white)
        }
    }
}

// MARK: - S3 · Hold near (give or receive)

struct HoldNearView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @AppStorage("swapName") private var myName = ""
    var role: NearbySwap.Role
    @State private var swap = NearbySwap()

    var body: some View {
        VStack(spacing: 0) {
            GridNavBar(title: isBefriending ? "Add a close friend" : (isGiving ? "Give a copy" : "Receive a sticker"), tint: .white) {
                NavIconButton(systemImage: "xmark", label: "Close", tint: .white) { swap.stop(); dismiss() }
            }
            if case .received(let gift) = swap.phase {
                ReceivedView(gift: gift) { swap.stop(); dismiss() }
            } else if case .befriended(let card) = swap.phase {
                FriendAddedView(card: card, via: .nearby) { swap.stop(); dismiss() }
            } else {
                PhonesTopToTop(closeness: closeness, done: isDone)
                    .frame(height: 280)
                    .padding(.top, Theme.Space.s24)
                VStack(spacing: Theme.Space.s8) {
                    Text(headline).font(.title2.bold()).multilineTextAlignment(.center)
                    Text(detail).font(.subheadline).foregroundStyle(newBlue.opacity(0.9))
                        .multilineTextAlignment(.center).monospacedDigit()
                }
                .foregroundStyle(.white)
                .padding(.horizontal, Grid.margin)
                .padding(.top, Theme.Space.s24)
                Spacer()
                if case .found(let name) = swap.phase, isGiving || isBefriending, !swap.supportsDistance {
                    PrimaryButton(title: isBefriending ? "Add \(name)" : "Give to \(name)", fill: newBlue) { swap.giveNow() }
                        .padding(.horizontal, Grid.margin)
                }
                Text(isBefriending
                     ? "Both of you open Seukku → Close friends → Add nearby. Works over Wi-Fi and Bluetooth; nothing goes through the internet."
                     : "Both of you open Seukku: one gives from a sticker, the other taps Receive in Friends → Swaps. Works over Wi-Fi and Bluetooth; nothing goes through the internet.")
                    .font(.footnote).foregroundStyle(.white.opacity(0.55)).multilineTextAlignment(.center)
                    .padding(.horizontal, Grid.margin).padding(.vertical, Theme.Space.s16)
            }
        }
        .background(Color(hex: "111111").ignoresSafeArea())
        .preferredColorScheme(.dark)
        .onAppear { swap.start(role, name: myName.isEmpty ? "A friend" : myName) }
        .onDisappear { swap.stop() }
        .sensoryFeedback(.success, trigger: isDone)
        .sensoryFeedback(.impact(weight: .light), trigger: foundName)
    }

    private var isGiving: Bool { if case .giving = role { true } else { false } }
    private var isBefriending: Bool { if case .befriending = role { true } else { false } }
    private var isDone: Bool { if case .sent = swap.phase { true } else { false } }
    private var foundName: String? { if case .found(let n) = swap.phase { n } else { nil } }

    /// 0 = far apart, 1 = touching (from the measured distance; 0.6 once found without UWB).
    private var closeness: Double {
        if isDone { return 1 }
        if let d = swap.distance { return max(0, min(1, 1 - Double(d - 0.05) / 0.5)) }
        if foundName != nil { return 0.6 }
        return 0.15
    }

    private var headline: String {
        switch swap.phase {
        case .idle, .searching: return "Looking for a friend nearby…"
        case .found(let name):
            if isGiving || isBefriending {
                return swap.supportsDistance ? "Bring the tops of your iPhones together" : "\(name)'s iPhone is here"
            }
            return "Hold your iPhone near \(name)'s"
        case .sent(let name): return "Given to \(name) ✓"
        case .received, .befriended: return ""
        case .failed: return "Couldn't look nearby"
        }
    }

    private var detail: String {
        switch swap.phase {
        case .found(let name):
            if let d = swap.distance { return "\(name) · \(Int((d * 100).rounded())) cm" }
            return "\(name)'s iPhone is nearby"
        case .failed(let message): return message
        case .sent: return "They got a copy. Yours stays in your Sticker Book."
        default:
            if isBefriending { return "Ask your friend to open Close friends → Add nearby." }
            return isGiving ? "Ask your friend to open Seukku → Friends → Swaps → Receive."
                            : "Ask your friend to open a sticker and tap Give to a friend."
        }
    }
}

/// Two iPhones, tops facing each other (like the NameDrop picture). They slide together as the distance
/// shrinks, and a ripple runs between the Dynamic Islands.
private struct PhonesTopToTop: View {
    var closeness: Double
    var done: Bool
    @State private var pulse = false

    var body: some View {
        GeometryReader { g in
            let gap = (1 - closeness) * 90 + 6
            let w = (g.size.width - gap) / 2 + 30
            ZStack {
                phone(colors: [Color(hex: "0A2A6B"), Color(hex: "5EA8FF")], flipped: false, width: w)
                    .offset(x: -(w / 2 + gap / 2))
                phone(colors: [Color(hex: "FF3B30"), Color(hex: "FF9F0A")], flipped: true, width: w)
                    .offset(x: w / 2 + gap / 2)
                ForEach(0..<3, id: \.self) { i in
                    Circle().stroke(.white.opacity(done ? 0.8 : 0.35), lineWidth: 2)
                        .frame(width: 60 + CGFloat(i) * 50, height: 60 + CGFloat(i) * 50)
                        .scaleEffect(pulse ? 1.25 : 0.8)
                        .opacity(pulse ? 0 : 1)
                        .animation(.easeOut(duration: 1.4).repeatForever(autoreverses: false).delay(Double(i) * 0.3), value: pulse)
                }
            }
            .frame(width: g.size.width, height: g.size.height)
            .animation(.spring(duration: 0.4), value: closeness)
        }
        .onAppear { pulse = true }
        .accessibilityHidden(true)
    }

    /// A phone lying on its side; its top edge (with the island) faces the middle.
    private func phone(colors: [Color], flipped: Bool, width: CGFloat) -> some View {
        ZStack(alignment: flipped ? .leading : .trailing) {
            RoundedRectangle(cornerRadius: 34, style: .continuous)
                .fill(LinearGradient(colors: colors, startPoint: flipped ? .leading : .trailing, endPoint: flipped ? .trailing : .leading))
                .overlay(RoundedRectangle(cornerRadius: 34, style: .continuous).stroke(Color(white: 0.75), lineWidth: 5))
            Capsule().fill(.black).frame(width: 16, height: 52).padding(.horizontal, 14)
            Text("9:41").font(.system(size: 40, weight: .semibold, design: .rounded)).foregroundStyle(.white.opacity(0.9))
                .rotationEffect(.degrees(flipped ? 90 : -90))
                .padding(.horizontal, 48)
        }
        .frame(width: width, height: 200)
    }
}

// MARK: - S4 · Received

private struct ReceivedView: View {
    @Environment(AppModel.self) private var model
    var gift: StickerGift
    var close: () -> Void
    @State private var added = false

    var body: some View {
        VStack(spacing: Theme.Space.s16) {
            Text("\(gift.from) gave you a sticker").font(.title3.bold()).foregroundStyle(.white).padding(.top, Theme.Space.s8)
            StickerPass(title: gift.title, art: art, madeOn: gift.madeOn, by: gift.from, footer: nil, stamp: "from \(gift.from) ♡")
                .padding(.horizontal, Grid.margin)
            Spacer(minLength: 0)
            PrimaryButton(title: added ? "Added ✓" : "Add to Sticker Book", fill: newBlue) {
                guard !added else { return }
                model.addGift(gift)
                added = true
            }
            .padding(.horizontal, Grid.margin)
            GhostButton(title: "Done", onDark: true, action: close).padding(.horizontal, Grid.margin)
            Text("Gifts count toward wear, and they always say who they came from.")
                .font(.footnote).foregroundStyle(.white.opacity(0.55)).padding(.bottom, Theme.Space.s8)
        }
        .sensoryFeedback(.success, trigger: added)
    }

    @ViewBuilder private var art: some View {
        if let data = gift.imagePNG, let image = UIImage(data: data) {
            Image(uiImage: image).resizable().scaledToFit()
        } else {
            StickerView(gift.starter, tint: Theme.tint(gift.tint))
        }
    }
}
