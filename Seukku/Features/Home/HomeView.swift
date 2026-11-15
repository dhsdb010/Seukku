import SwiftUI
import SeukkuKit

/// 01 Home — the active Lock Screen preview plus countdown and Daily Snap status.
struct HomeView: View {
    @Environment(AppModel.self) private var model
    var openStudio: () -> Void
    var openCountdown: () -> Void
    var openStickerBook: () -> Void
    var openCamera: () -> Void
    var openSync: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Seukku 스꾸").font(.handwritten(34)).foregroundStyle(Theme.ink)
                    Text("Your lock screen, decorated").font(.system(size: 15)).foregroundStyle(Theme.inkMuted)
                }
                Spacer()
                Button(action: openStickerBook) {
                    Image(systemName: "book.closed").font(.system(size: 20)).foregroundStyle(Theme.ink)
                        .frame(width: 44, height: 44)
                }
                .accessibilityLabel("Sticker Book")
            }
            .padding(.horizontal, 24)
            .padding(.top, 8)

            Spacer(minLength: 12)

            Button(action: openStudio) {
                LockScreenView()
                    .frame(width: 221)
                    .clipShape(RoundedRectangle(cornerRadius: 30))
                    .shadow(color: Theme.ink.opacity(0.22), radius: 15, y: 12)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Active Lock Screen preview. Opens Studio.")

            Button(action: openSync) {
                Text(syncedLabel).font(.system(size: 13)).foregroundStyle(Theme.inkMuted)
            }
            .padding(.top, 14)

            Spacer(minLength: 12)

            HStack(spacing: 12) {
                StatusCard(tag: "COUNTDOWN", value: model.countdown.dLabel(), detail: model.countdown.title, color: Theme.accentPink, action: openCountdown)
                StatusCard(tag: "DAILY SNAP", value: "Waiting ✿", detail: "Window 1–6 PM · \(model.snapStreak)-day streak", color: Theme.mint, action: openCamera)
            }
            .padding(.horizontal, 24)

            PrimaryButton(title: "Edit in Studio", action: openStudio)
                .padding(.horizontal, 24)
                .padding(.top, 20)
                .padding(.bottom, 8)
        }
        .background(Theme.studioBackground.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
    }

    private var syncedLabel: String {
        guard let d = model.lastSynced else { return "Not synced yet · tap to set up" }
        return "Synced today \(d.formatted(date: .omitted, time: .shortened)) · tap to refresh"
    }
}

private struct StatusCard: View {
    var tag: String
    var value: String
    var detail: String
    var color: Color
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 4) {
                Capsule().fill(color).frame(width: 28, height: 6)
                Text(tag).font(.system(size: 12, weight: .semibold)).foregroundStyle(Theme.inkMuted)
                Text(value).font(.numeral(22)).foregroundStyle(Theme.ink)
                Text(detail).font(.system(size: 12)).foregroundStyle(Theme.inkMuted).lineLimit(2, reservesSpace: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(14)
            .background(RoundedRectangle(cornerRadius: Theme.Radius.md).fill(Theme.surface))
        }
        .buttonStyle(.plain)
    }
}
