import SwiftUI
import SeukkuKit

/// "Working for": pick the sticker this block develops (design/FOCUS_TIMER.md §13.3).
struct RewardPicker: View {
    @Binding var selection: FocusReward
    var onDark = false

    var body: some View {
        HStack(spacing: 4) {
            Text("Working for")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(onDark ? Color.white.opacity(0.7) : Theme.inkMuted)
            Spacer(minLength: 8)
            ForEach(FocusReward.choices, id: \.self) { r in
                let on = r == selection
                Button { selection = r } label: {
                    StickerView(r.shape, tint: Theme.tint(r.tint), outline: 8)
                        .frame(width: 28, height: 28)
                        .frame(width: 44, height: 44)
                        .background(Circle().fill(on ? (onDark ? Color.white.opacity(0.14) : Color.white) : .clear))
                        .overlay(Circle().stroke(on ? (onDark ? Color.white : FocusPalette.ink) : .clear, lineWidth: 1.5))
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(r.name) sticker")
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .sensoryFeedback(.selection, trigger: selection)
    }
}

/// The sticker developing during a block, with how far along it is.
struct RewardProgress: View {
    @Environment(AppModel.self) private var model
    var session: FocusSession
    var now: Date
    var onDark = false

    /// A planned block develops the goal pack's next sticker: name it, with its number in the pack.
    private var title: String {
        let reward = session.reward ?? .default
        guard session.planned != nil, let pack = model.goalPack, let progress = model.packProgress else { return "\(reward.name) sticker" }
        let next = progress.next
        return "“\(pack.stickers[next.index].name)” · \(next.index + 1) of \(pack.stickers.count)\(next.holo ? " holo" : "")"
    }

    var body: some View {
        let reward = session.reward ?? .default
        let developed = FocusReward.developed(session, at: now)
        HStack(spacing: 10) {
            DevelopingSticker(reward.shape, tint: Theme.tint(reward.tint), developed: developed)
                .frame(width: 40, height: 40)
            Text("\(title) · \(Int(developed * 100))% developed")
                .font(.footnote.weight(.medium)).monospacedDigit()
                .foregroundStyle(onDark ? Color.white.opacity(0.7) : Theme.inkMuted)
        }
        .accessibilityElement(children: .combine)
    }
}
