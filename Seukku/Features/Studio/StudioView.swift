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

    enum StudioSheet: String, Identifiable {
        case templates, stickers, text, layers
        var id: String { rawValue }
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button { dismiss() } label: {
                    Image(systemName: "xmark").font(.system(size: 18, weight: .medium)).frame(width: 44, height: 44)
                }
                .accessibilityLabel("Close Studio")
                Spacer()
                Text("Studio").font(.system(size: 17, weight: .semibold))
                Spacer()
                Button(action: apply) {
                    Text(applying ? "…" : "Apply").font(.system(size: 17, weight: .semibold)).foregroundStyle(.white)
                        .padding(.horizontal, 16).padding(.vertical, 8)
                        .background(Capsule().fill(Theme.ink))
                }
                .disabled(applying)
            }
            .foregroundStyle(Theme.ink)
            .padding(.horizontal, 16)

            LockScreenView(showsSafeZones: true, selection: $selection)
                .clipShape(RoundedRectangle(cornerRadius: 28))
                .shadow(color: Theme.ink.opacity(0.18), radius: 12, y: 8)
                .padding(.horizontal, 44)
                .padding(.top, 8)
                .frame(maxHeight: .infinity)
                .overlay(alignment: .bottom) { zoneWarning }

            HStack(spacing: 0) {
                ToolButton(title: "Templates", systemImage: "square.grid.2x2") { sheet = .templates }
                ToolButton(title: "Stickers", systemImage: "note") { sheet = .stickers }
                ToolButton(title: "Photos", systemImage: "photo") { model.addLayer(.photo(assetName: nil, caption: "add a caption"), width: 0.37) }
                ToolButton(title: "Text", systemImage: "textformat") { sheet = .text }
                ToolButton(title: "Widgets", systemImage: "clock") { dismiss() }
                ToolButton(title: "Layers", systemImage: "square.3.layers.3d") { sheet = .layers }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 4)
            .background(RoundedRectangle(cornerRadius: Theme.Radius.lg).fill(Theme.surface).shadow(color: Theme.ink.opacity(0.1), radius: 8, y: 4))
            .padding(.horizontal, 16)
            .padding(.bottom, 4)
        }
        .background(Theme.studioBackground.ignoresSafeArea())
        .sheet(item: $sheet) { which in
            switch which {
            case .templates: TemplatesSheet().presentationDetents([.fraction(0.72), .large])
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

/// 03 Templates & Ideas.
struct TemplatesSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var filter: CountdownCategory?

    var body: some View {
        let category = filter ?? model.countdown.category
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Templates").font(.system(size: 22, weight: .bold))
                    Text("Picked for: \(model.countdown.title.components(separatedBy: " ·").first ?? "") · \(model.countdown.daysLeft()) days left")
                        .font(.system(size: 14)).foregroundStyle(Theme.inkMuted)
                }
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ChipView(title: "✨ For you", isSelected: filter == nil) { filter = nil }
                        ForEach(CountdownCategory.allCases) { c in
                            ChipView(title: c.title, isSelected: filter == c) { filter = c }
                        }
                    }
                }
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 12) {
                        ForEach(Recommendations.templates(for: category)) { t in
                            Button { model.applyTemplate(t) } label: {
                                VStack(alignment: .leading, spacing: 8) {
                                    LinearGradient(colors: [Color(hex: t.gradient.0), Color(hex: t.gradient.1)], startPoint: .top, endPoint: .bottom)
                                        .frame(width: 110, height: 200)
                                        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.md))
                                        .overlay(RoundedRectangle(cornerRadius: Theme.Radius.md).stroke(model.board.templateID == t.id ? Theme.accentPink : Theme.line, lineWidth: model.board.templateID == t.id ? 3 : 1))
                                    Text(t.name).font(.system(size: 13, weight: .semibold)).foregroundStyle(Theme.ink)
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                Text("Words for your countdown").font(.system(size: 15, weight: .semibold))
                FlowWords(words: Recommendations.words(for: category, daysLeft: model.countdown.daysLeft())) { w in
                    model.addLayer(.word(w), width: 0.5); dismiss()
                }
                Text("Tip: tap a word to drop it on the canvas. If it lands on the clock, Studio offers to move it.")
                    .font(.system(size: 12)).foregroundStyle(Theme.inkMuted)
            }
            .padding(24)
        }
        .background(Theme.surface)
    }
}

struct FlowWords: View {
    var words: [String]
    var onPick: (String) -> Void
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach(Array(words.enumerated()), id: \.offset) { i, w in
                Button { onPick(w) } label: { WordStickerView(w).rotationEffect(.degrees(i.isMultiple(of: 2) ? -3 : 3)) }
                    .buttonStyle(.plain)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct StickerPickerSheet: View {
    @Environment(AppModel.self) private var model
    var onPick: (LayerKind) -> Void
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text("Stickers").font(.system(size: 22, weight: .bold))
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 4), spacing: 12) {
                    ForEach(StarterSticker.allCases, id: \.self) { k in
                        Button { onPick(.starter(k, tint: Self.tintName(k))) } label: {
                            StickerView(k, tint: StickerView.defaultTint(k)).padding(8)
                        }.buttonStyle(.plain)
                    }
                    Button { onPick(.tape(tint: "mint")) } label: {
                        TapeShape().fill(Theme.mint.opacity(0.85)).frame(height: 18).padding(8)
                    }.buttonStyle(.plain).accessibilityLabel("Washi tape")
                }
                Text("From your Sticker Book").font(.system(size: 15, weight: .semibold)).padding(.top, 8)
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

    static func tintName(_ k: StarterSticker) -> String {
        switch k { case .star: "butter"; case .heart: "pink"; case .cloud: "sky"; case .mug: "lilac" }
    }
}

struct WordPickerSheet: View {
    @Environment(AppModel.self) private var model
    var onPick: (String) -> Void
    @State private var custom = ""
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Add words").font(.system(size: 22, weight: .bold))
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
                        Text(name(layer)).font(.system(size: 15, weight: .medium))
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

    private func name(_ l: CanvasLayer) -> String {
        switch l.kind {
        case .starter(let k, _): "\(k.rawValue.capitalized) sticker"
        case .collected: "Daily Snap sticker"
        case .word(let t): "“\(t)”"
        case .tape: "Washi tape"
        case .photo(_, let c): "Photo · \(c)"
        }
    }
}
