import SwiftUI
import SeukkuKit

/// 09 Sync to Lock Screen — iOS has no wallpaper API, so a one-time Shortcut applies the rendered PNG.
struct SyncOnboardingView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Space.s24) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Put it on your Lock Screen").font(.swissTitle).foregroundStyle(Theme.ink).accessibilityAddTraits(.isHeader)
                    Text("iOS has no wallpaper API, so Seukku uses a one-time Shortcut. After setup it's one tap, or automatic.")
                        .font(.subheadline).foregroundStyle(Theme.inkMuted)
                }

                VStack(spacing: 8) {
                    action("Get Today's Seukku Wallpaper", color: Theme.accentPink, glyph: "스")
                    Image(systemName: "arrow.down").font(.system(size: 14, weight: .bold)).foregroundStyle(.white.opacity(0.5))
                    action("Set Wallpaper Photo · Lock Screen", color: Theme.sky, glyph: "▣")
                }
                .padding(14)
                .background(RoundedRectangle(cornerRadius: 18).fill(Color(red: 0.2, green: 0.18, blue: 0.24)))
                .accessibilityElement(children: .combine)
                .accessibilityLabel("Shortcut: Get Today's Seukku Wallpaper, then Set Wallpaper Photo on the Lock Screen")

                CardStack {
                    step(1, "Add the Seukku Shortcut", "Opens Shortcuts with everything filled in.")
                    RowDivider()
                    step(2, "Tap Apply in Studio", "Seukku saves your design; the Shortcut sets it.")
                    RowDivider()
                    step(3, "Optional: make it automatic", "Shortcuts → Automation → Time of Day → Run Immediately.")
                }

                VStack(spacing: 12) {
                    PrimaryButton(title: "Add Shortcut") {
                        // TODO(T-21): replace with the published iCloud Shortcut link.
                        if let url = URL(string: "shortcuts://") { openURL(url) }
                    }
                    GhostButton(title: "I'll do it later") { dismiss() }
                }
                .padding(.top, Theme.Space.s8)
            }
            .padding(.horizontal, Grid.margin)
            .padding(.vertical, Theme.Space.s32)
        }
        .background(Theme.studioBackground.ignoresSafeArea())
    }

    private func action(_ title: String, color: Color, glyph: String) -> some View {
        HStack(spacing: 10) {
            RoundedRectangle(cornerRadius: 7).fill(color).frame(width: 28, height: 28)
                .overlay(Text(glyph).font(.handwritten(18)).foregroundStyle(.white))
            Text(title).font(.footnote.weight(.semibold)).foregroundStyle(.white)
            Spacer()
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 12).fill(Color(red: 0.29, green: 0.27, blue: 0.33)))
    }

    private func step(_ n: Int, _ title: String, _ detail: String) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Circle().fill(Theme.ink).frame(width: 28, height: 28)
                .overlay(Text("\(n)").font(.system(size: 14, weight: .bold)).foregroundStyle(.white))
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.headline).foregroundStyle(Theme.ink)
                Text(detail).font(.footnote).foregroundStyle(Theme.inkMuted).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 16).padding(.vertical, 14)
    }
}
