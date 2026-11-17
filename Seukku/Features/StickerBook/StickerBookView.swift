import SwiftUI
import SeukkuKit

/// 08 Sticker Book — every Daily Snap becomes a collectible sticker.
/// Swiss frame: back control on the margin, flush-left Display title, streak as a hero number,
/// 3-up grid (2+2+2 columns). Sticker prompts are content, so they keep the handwritten face.
struct StickerBookView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    var openCamera: () -> Void
    @State private var tab = 0
    @State private var opened: CollectedSticker?

    var body: some View {
        VStack(spacing: 0) {
            GridNavBar(title: "") {
                NavIconButton(systemImage: "chevron.left", label: "Back") { dismiss() }
            }

            ScrollView {
                VStack(alignment: .leading, spacing: Theme.Space.s16) {
                    Text("Sticker Book").font(.swissDisplay).foregroundStyle(Theme.ink)
                        .accessibilityAddTraits(.isHeader)

                    VStack(alignment: .leading, spacing: 4) {
                        Text("Streak").swissLabel()
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            HeroNumber(text: "\(model.snapStreak)")
                            Text("days").font(.headline).foregroundStyle(Theme.ink)
                        }
                        Text("Next snap: a random time, 1–6 PM").font(.footnote).foregroundStyle(Theme.inkMuted)
                    }
                    .accessibilityElement(children: .combine)

                    Picker("Sticker set", selection: $tab) {
                        Text("Collected (\(model.stickers.count))").tag(0)
                        Text("Starter packs").tag(1)
                    }
                    .pickerStyle(.segmented)

                    SectionLabel(text: Date.now.formatted(.dateTime.month(.wide)))

                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: Grid.gutter), count: 3), spacing: Grid.gutter) {
                        if tab == 0 {
                            ForEach(model.stickers) { st in
                                Button { opened = st } label: { cell(st) }.buttonStyle(.plain)
                                    .accessibilityHint("Open the sticker pass to give a copy")
                            }
                            Button(action: openCamera) {
                                VStack(spacing: 4) {
                                    Image(systemName: "plus").font(.system(size: 20))
                                    Text("Snap now").font(.footnote.weight(.medium)).foregroundStyle(Theme.inkMuted)
                                }
                                .foregroundStyle(Theme.ink)
                                .frame(maxWidth: .infinity, minHeight: 128)
                                .overlay(RoundedRectangle(cornerRadius: Theme.Radius.md).stroke(Theme.line, style: StrokeStyle(lineWidth: 1.5, dash: [6, 4])))
                            }
                            .buttonStyle(.plain)
                        } else {
                            ForEach(StarterSticker.allCases, id: \.self) { k in
                                StickerView(k, tint: StickerView.defaultTint(k)).frame(width: 64, height: 64)
                                    .frame(maxWidth: .infinity, minHeight: 128)
                                    .background(RoundedRectangle(cornerRadius: Theme.Radius.md).fill(Theme.surface))
                                    .accessibilityLabel("\(k.rawValue) sticker")
                            }
                        }
                    }
                }
                .padding(.horizontal, Grid.margin)
                .padding(.top, Theme.Space.s8)
                .padding(.bottom, Theme.Space.s24)
            }
        }
        .background(Theme.studioBackground.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .navigationDestination(item: $opened) { StickerPassView(sticker: $0) }
    }

    /// Cell content is flush-left: sticker, date (label), prompt (handwritten content).
    private func cell(_ st: CollectedSticker) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Group {
                if let id = st.imageID, let image = model.stickerImage(id) {
                    Image(uiImage: image).resizable().scaledToFit()
                } else if st.developed < 1 || st.holo {
                    DevelopingSticker(st.shape, tint: Theme.tint(st.tint), developed: st.developed, holo: st.holo)
                } else {
                    StickerView(st.shape, tint: Theme.tint(st.tint))
                }
            }
            .frame(width: 64, height: 64)
            .frame(maxWidth: .infinity)
            Text(st.date.formatted(.dateTime.month(.abbreviated).day())).swissLabel()
            Text(st.prompt.replacingOccurrences(of: "something ", with: ""))
                .font(.handwritten(17)).foregroundStyle(Theme.ink).lineLimit(1)
            if let from = st.fromName {
                Text("from \(from)").font(.caption2.weight(.semibold)).foregroundStyle(Theme.accentPink)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: Theme.Radius.md).fill(Theme.surface))
        .accessibilityElement(children: .combine)
    }
}
