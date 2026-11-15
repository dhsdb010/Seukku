import SwiftUI
import SeukkuKit

/// 08 Sticker Book — every Daily Snap becomes a collectible sticker.
struct StickerBookView: View {
    @Environment(AppModel.self) private var model
    var openCamera: () -> Void
    @State private var tab = 0

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Sticker Book").font(.handwritten(34)).foregroundStyle(Theme.ink)

                HStack(spacing: 12) {
                    StickerView(.star, tint: Theme.butter).frame(width: 36, height: 36)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(model.snapStreak)-day streak").font(.system(size: 17, weight: .bold))
                        Text("Next Daily Snap: random time, 1–6 PM").font(.system(size: 13)).foregroundStyle(Theme.inkMuted)
                    }
                    Spacer()
                }
                .padding(.horizontal, 16).padding(.vertical, 14)
                .background(RoundedRectangle(cornerRadius: Theme.Radius.md).fill(Theme.butter))

                Picker("", selection: $tab) {
                    Text("Collected (\(model.stickers.count))").tag(0)
                    Text("Starter packs").tag(1)
                }
                .pickerStyle(.segmented)

                Text(Date.now.formatted(.dateTime.month(.wide))).font(.system(size: 20, weight: .bold))

                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 3), spacing: 12) {
                    if tab == 0 {
                        ForEach(model.stickers) { st in
                            VStack(spacing: 4) {
                                StickerView(st.shape, tint: Theme.tint(st.tint)).frame(width: 64, height: 64)
                                Text(st.date.formatted(.dateTime.month(.abbreviated).day())).font(.system(size: 13, weight: .semibold))
                                Text("“\(st.prompt.replacingOccurrences(of: "something ", with: ""))”").font(.system(size: 12)).foregroundStyle(Theme.inkMuted).lineLimit(1)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(RoundedRectangle(cornerRadius: Theme.Radius.md).fill(Theme.surface))
                        }
                        Button(action: openCamera) {
                            VStack(spacing: 4) {
                                Image(systemName: "plus").font(.system(size: 20))
                                Text("Snap now").font(.system(size: 13, weight: .medium)).foregroundStyle(Theme.inkMuted)
                            }
                            .foregroundStyle(Theme.ink)
                            .frame(maxWidth: .infinity, minHeight: 128)
                            .overlay(RoundedRectangle(cornerRadius: Theme.Radius.md).stroke(Theme.line, style: StrokeStyle(lineWidth: 2, dash: [6, 4])))
                        }
                        .buttonStyle(.plain)
                    } else {
                        ForEach(StarterSticker.allCases, id: \.self) { k in
                            StickerView(k, tint: StickerView.defaultTint(k)).frame(width: 64, height: 64)
                                .frame(maxWidth: .infinity).padding(.vertical, 20)
                                .background(RoundedRectangle(cornerRadius: Theme.Radius.md).fill(Theme.surface))
                        }
                    }
                }
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 24)
        }
        .background(Theme.paper.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
    }
}
