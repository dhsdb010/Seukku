import SwiftUI
import SeukkuKit

/// 02 Lock Screen Studio — free-form canvas with safe-zone guides and the bottom toolbar.
struct StudioView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    var showTemplatesOnAppear = false
    var onApply: () -> Void

    @State private var selection: UUID?
    @State private var sheet: StudioSheet?
    @State private var applying = false
    @State private var isDragging = false

    enum StudioSheet: String, Identifiable {
        case templates, stickers, text, layers
        var id: String { rawValue }
    }

    var body: some View {
        VStack(spacing: 0) {
            GridNavBar(title: "Studio") {
                NavIconButton(systemImage: "xmark", label: "Close Studio") { dismiss() }
            } trailing: {
                NavTextButton(title: applying ? "Applying…" : "Apply", action: apply)
                    .disabled(applying)
            }

            LockScreenView(showsSafeZones: true, selection: $selection, isDragging: $isDragging)
                .clipShape(RoundedRectangle(cornerRadius: 28))
                .shadow(color: Theme.ink.opacity(0.18), radius: 12, y: 8)
                .padding(.horizontal, 44)
                .padding(.top, 8)
                .frame(maxHeight: .infinity)
                .overlay(alignment: .bottom) { zoneWarning }

            // 5 equal cells spanning grid columns 1–6 (24 pt margins). Widgets live in Countdown, not here.
            HStack(spacing: 0) {
                ToolButton(title: "Templates", systemImage: "square.grid.2x2") { sheet = .templates }
                ToolButton(title: "Stickers", systemImage: "seal") { sheet = .stickers }
                ToolButton(title: "Photo", systemImage: "photo") { model.addLayer(.photo(assetName: nil, caption: "add a caption"), width: 0.37) }
                ToolButton(title: "Text", systemImage: "textformat") { sheet = .text }
                ToolButton(title: "Layers", systemImage: "square.3.layers.3d") { sheet = .layers }
            }
            .padding(.horizontal, Theme.Space.s8)
            .padding(.vertical, Theme.Space.s4)
            .background(RoundedRectangle(cornerRadius: Theme.Radius.lg).fill(Theme.surface))
            .padding(.horizontal, Theme.Space.s24)
            .padding(.bottom, Theme.Space.s4)
        }
        .background(Theme.studioBackground.ignoresSafeArea())
        .sheet(item: $sheet) { which in
            switch which {
            case .templates: TemplatesSheet().presentationDetents([.medium, .large])
            case .stickers: StickerPickerSheet { kind in model.addLayer(kind, width: 0.24); sheet = nil }.presentationDetents([.medium])
            case .text: WordPickerSheet { word in model.addLayer(.word(word), width: 0.5); sheet = nil }.presentationDetents([.medium])
            case .layers: LayersSheet(selection: $selection).presentationDetents([.medium, .large])
            }
        }
        .task {
            // Wait for the full-screen cover to finish presenting before stacking a sheet on it.
            guard showTemplatesOnAppear else { return }
            try? await Task.sleep(for: .milliseconds(600))
            sheet = .templates
        }
    }

    /// Warns when the selected item covers the clock or widgets (they would hide it on the real Lock Screen).
    @ViewBuilder private var zoneWarning: some View {
        if let id = selection, let layer = model.board.layers.first(where: { $0.id == id }),
           let zone = SafeZones.overlaps(layer.normalizedFrame()).first, zone != .liveActivity || model.showsLiveActivity {
            Button {
                if let i = model.board.layers.firstIndex(where: { $0.id == id }) {
                    withAnimation(.snappy) { model.board.layers[i].center = SafeZones.nudgedOutOfClock(layer.normalizedFrame()) }
                }
            } label: {
                Label("Covers the \(zone == .clock ? "clock" : zone == .widgets ? "widgets" : "Live Activity") · Move it", systemImage: "exclamationmark.triangle.fill")
                    .font(.system(size: 13, weight: .semibold))
                    .padding(.horizontal, 12).padding(.vertical, 8)
                    .background(Capsule().fill(Theme.butter))
                    .foregroundStyle(Theme.ink)
            }
            .padding(.bottom, 12)
            .transition(.move(edge: .bottom).combined(with: .opacity))
        }
    }

    private func apply() {
        applying = true
        Task { @MainActor in
            defer { applying = false }
            WallpaperRenderer.renderAndSave(model: model)
            model.publishToWidgets()
            model.lastSynced = .now
            dismiss()
            onApply()
        }
    }
}

/// 03 Templates & Ideas — opens at half height so the canvas stays visible.
struct TemplatesSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var filter: CountdownCategory?

    var body: some View {
        let category = filter ?? model.countdown.category
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Space.s16) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Templates").font(.swissTitle).foregroundStyle(Theme.ink)
                    Text("For \(model.countdown.title) · \(model.countdown.dLabel())").swissLabel()
                }
                FlowLayout(spacing: 8, lineSpacing: 0) {
                    ChipView(title: "For you", isSelected: filter == nil) { filter = nil }
                    ForEach(CountdownCategory.allCases) { c in
                        ChipView(title: c.title, isSelected: filter == c) { filter = c }
                    }
                }
                // 3 cards = a 2+2+2 span of the grid.
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: Grid.gutter, alignment: .top), count: 3), spacing: Theme.Space.s16) {
                    ForEach(Recommendations.templates(for: category)) { t in
                        let selected = model.board.templateID == t.id
                        Button { model.applyTemplate(t) } label: {
                            VStack(alignment: .leading, spacing: 8) {
                                LinearGradient(colors: [Color(hex: t.gradient.0), Color(hex: t.gradient.1)], startPoint: .top, endPoint: .bottom)
                                    .aspectRatio(0.55, contentMode: .fit)
                                    .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.md))
                                    .overlay(RoundedRectangle(cornerRadius: Theme.Radius.md)
                                        .stroke(selected ? Theme.ink : Theme.line, lineWidth: selected ? 2 : 1))
                                Text(t.name).font(.footnote.weight(.semibold)).foregroundStyle(Theme.ink).lineLimit(1)
                            }
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(selected ? .isSelected : [])
                    }
                }
                SectionLabel(text: "Words")
                FlowWords(words: Recommendations.words(for: category, daysLeft: model.countdown.daysLeft())) { w in
                    model.addLayer(.word(w), width: 0.5); dismiss()
                }
            }
            .padding(.horizontal, Grid.margin)
            .padding(.vertical, Theme.Space.s24)
        }
        .background(Theme.surface)
    }
}

/// Word stickers in a wrapping row (they are content, so Gaegu and a slight tilt are allowed).
struct FlowWords: View {
    var words: [String]
    var onPick: (String) -> Void
    var body: some View {
        FlowLayout(spacing: 10, lineSpacing: 12) {
            ForEach(Array(words.enumerated()), id: \.offset) { i, w in
                Button { onPick(w) } label: { WordStickerView(w, size: 18).rotationEffect(.degrees(i.isMultiple(of: 2) ? -2 : 2)) }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Add word: \(w)")
            }
        }
        .padding(.vertical, 4)
    }
}

struct StickerPickerSheet: View {
    @Environment(AppModel.self) private var model
    var onPick: (LayerKind) -> Void
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text("Stickers").font(.swissTitle)
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 4), spacing: 12) {
                    ForEach(StarterSticker.allCases, id: \.self) { k in
                        Button { onPick(.starter(k, tint: k.defaultTintName)) } label: {
                            StickerView(k, tint: StickerView.defaultTint(k)).padding(8)
                        }.buttonStyle(.plain)
                    }
                    Button { onPick(.tape(tint: "mint")) } label: {
                        TapeShape().fill(Theme.mint.opacity(0.85)).frame(height: 18).padding(8)
                    }.buttonStyle(.plain).accessibilityLabel("Washi tape")
                }
                SectionLabel(text: "From your Sticker Book")
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 4), spacing: 12) {
                    ForEach(model.stickers) { st in
                        Button { onPick(.starter(st.shape, tint: st.tint)) } label: {
                            StickerView(st.shape, tint: Theme.tint(st.tint)).padding(8)
                        }.buttonStyle(.plain)
                    }
                }
            }
            .padding(24)
        }
    }
}

struct WordPickerSheet: View {
    @Environment(AppModel.self) private var model
    var onPick: (String) -> Void
    @State private var custom = ""
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Add words").font(.swissTitle)
            HStack {
                TextField("Write anything…", text: $custom).textFieldStyle(.roundedBorder)
                Button("Add") { if !custom.isEmpty { onPick(custom) } }.disabled(custom.isEmpty)
            }
            FlowWords(words: Recommendations.words(for: model.countdown.category, daysLeft: model.countdown.daysLeft()), onPick: onPick)
            Spacer()
        }
        .padding(24)
    }
}

struct LayersSheet: View {
    @Environment(AppModel.self) private var model
    @Binding var selection: UUID?
    var body: some View {
        @Bindable var model = model
        NavigationStack {
            List {
                ForEach(model.board.layers.reversed()) { layer in
                    HStack(spacing: 12) {
                        RoundedRectangle(cornerRadius: 8).fill(Theme.butter).frame(width: 36, height: 36)
                        Text(layer.kind.displayName).font(.system(size: 15, weight: .medium))
                        Spacer()
                        if selection == layer.id { Image(systemName: "checkmark").foregroundStyle(Theme.accentPink) }
                    }
                    .contentShape(Rectangle())
                    .onTapGesture { selection = layer.id }
                }
                .onDelete { idx in
                    let ids = idx.map { Array(model.board.layers.reversed())[$0].id }
                    model.board.layers.removeAll { ids.contains($0.id) }
                }
                .onMove { from, to in
                    var reversed = Array(model.board.layers.reversed())
                    reversed.move(fromOffsets: from, toOffset: to)
                    model.board.layers = reversed.reversed()
                }
            }
            .navigationTitle("Layers")
            .toolbar { EditButton() }
        }
    }
}
