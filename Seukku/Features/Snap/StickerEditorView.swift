import SwiftUI
import SeukkuKit

/// E2/E3 · Edit zone (Figma page "v0.7 Make · Show · Swap"): the step between the photo and the sticker.
/// Cutout and Shape re-run the on-device cutout; Border, Finish, Text and Adjust only re-style it, so they're instant.
/// Every change can be undone.
struct StickerEditorView: View {
    let photo: UIImage
    var holoUnlocked = false
    var onBack: () -> Void
    var onDone: (UIImage, StickerCutout.Kind, Int) -> Void

    enum Tool: String, CaseIterable, Identifiable {
        case cutout, shape, border, finish, text, adjust
        var id: Self { self }
        var title: String { rawValue.capitalized }
        var icon: String {
            switch self {
            case .cutout: "scissors"
            case .shape: "square.on.circle"
            case .border: "square.dashed"
            case .finish: "sparkles"
            case .text: "textformat"
            case .adjust: "crop.rotate"
            }
        }
    }

    /// One undo step: how the subject was lifted, and how it's styled.
    struct Snapshot: Equatable {
        var mode: StickerCutoutService.Mode
        var style: StickerStyle
    }

    @State private var source: StickerSource
    @State private var current: Snapshot
    @State private var history: [Snapshot]
    @State private var position = 0
    @State private var tool: Tool = .border
    @State private var preview: UIImage?
    @State private var isLifting = false
    @State private var isFinishing = false
    @State private var renderTask: Task<Void, Never>?
    @FocusState private var textFocused: Bool

    init(photo: UIImage, source: StickerSource, mode: StickerCutoutService.Mode = .auto, holoUnlocked: Bool = false,
         onBack: @escaping () -> Void, onDone: @escaping (UIImage, StickerCutout.Kind, Int) -> Void) {
        self.photo = photo
        self.holoUnlocked = holoUnlocked
        self.onBack = onBack
        self.onDone = onDone
        let first = Snapshot(mode: mode, style: StickerStyle())
        _source = State(initialValue: source)
        _current = State(initialValue: first)
        _history = State(initialValue: [first])
    }

    private static let handwriting: UIFont? = UIFont(name: "Gaegu-Bold", size: 40)
    private let dark = Color(red: 0.05, green: 0.05, blue: 0.05)

    var body: some View {
        VStack(spacing: 0) {
            GridNavBar(title: "Edit sticker", tint: .white) {
                NavIconButton(systemImage: "chevron.left", label: "Back to camera", tint: .white, action: onBack)
            }

            canvas
                .padding(.horizontal, Grid.margin)
                .padding(.top, Theme.Space.s8)

            HStack(spacing: Theme.Space.s16) {
                iconButton("arrow.uturn.backward", "Undo", enabled: position > 0) { step(-1) }
                iconButton("arrow.uturn.forward", "Redo", enabled: position < history.count - 1) { step(1) }
                Spacer()
                Text(cutoutLabel).font(.caption.weight(.medium)).foregroundStyle(.white.opacity(0.55))
            }
            .padding(.horizontal, Grid.margin)
            .padding(.top, Theme.Space.s12)

            toolBar.padding(.top, Theme.Space.s12)
            Rectangle().fill(.white.opacity(0.1)).frame(height: 1).padding(.horizontal, Grid.margin).padding(.top, Theme.Space.s12)

            ScrollView { panel.padding(.horizontal, Grid.margin).padding(.top, Theme.Space.s16) }
                .scrollBounceBehavior(.basedOnSize)

            PrimaryButton(title: isFinishing ? "Making…" : "Make sticker", fill: Theme.snapBlue, action: finish)
                .disabled(isLifting || isFinishing)
                .padding(.horizontal, Grid.margin)
                .padding(.bottom, Theme.Space.s16)
        }
        .background(dark.ignoresSafeArea())
        .preferredColorScheme(.dark)
        .onAppear(perform: render)
        .onChange(of: current.style) { _, _ in render() }
    }

    // MARK: Canvas

    private var canvas: some View {
        ZStack {
            Checkerboard().clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            if let preview {
                Image(uiImage: preview).resizable().scaledToFit().accessibilityLabel("Sticker preview")
            }
            // The sticker rule grid ring (r86 on the 280 artboard), so people see where it'll sit.
            GeometryReader { g in
                Circle().stroke(Theme.snapBlue.opacity(0.55), style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
                    .frame(width: g.size.width * 172 / 280, height: g.size.width * 172 / 280)
                    .position(x: g.size.width / 2, y: g.size.height / 2)
            }
            .allowsHitTesting(false)
            if isLifting {
                ProgressView("Cutting it out…").tint(.white).foregroundStyle(.white)
                    .padding(12).background(.black.opacity(0.6), in: RoundedRectangle(cornerRadius: 12))
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .frame(maxWidth: 342)
        .layoutPriority(1)   // the tool panel scrolls; the canvas keeps its full size
    }

    private var cutoutLabel: String {
        switch source.kind {
        case .shape(let s): "\(s.displayName) crop"
        case .document: "Paper, straightened"
        case .person: "Person · on-device"
        case .subject: source.subjectCount > 1 ? "Found \(source.subjectCount) things · used the biggest" : "Cutout · on-device"
        }
    }

    // MARK: Tools

    private var toolBar: some View {
        HStack(spacing: 4) {
            ForEach(Tool.allCases) { t in
                Button { tool = t; textFocused = t == .text } label: {
                    VStack(spacing: 4) {
                        Image(systemName: t.icon).font(.system(size: 18))
                        Text(t.title).font(.system(size: 11, weight: tool == t ? .semibold : .medium))
                    }
                    .foregroundStyle(tool == t ? .white : .white.opacity(0.55))
                    .frame(maxWidth: .infinity, minHeight: 56)
                    .background(RoundedRectangle(cornerRadius: 12).fill(.white.opacity(tool == t ? 0.12 : 0)))
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(tool == t ? .isSelected : [])
            }
        }
        .padding(.horizontal, Grid.margin)
    }

    @ViewBuilder private var panel: some View {
        switch tool {
        case .cutout:
            section("CUTOUT") {
                chips([("Auto", StickerCutoutService.Mode.auto), ("Object", .subject), ("Person", .person), ("Paper", .document)],
                      selected: shownMode == .auto || isShape(shownMode) ? current.mode : shownMode) { setMode($0) }
                note("Runs on your phone. Nothing is uploaded.")
            }
        case .shape:
            section("SHAPE") {
                chips([("Cutout", StickerCutoutService.Mode.auto), ("Circle", .shape(.circle)), ("Stamp", .shape(.stamp)), ("Ticket", .shape(.ticket))],
                      selected: isShape(shownMode) ? shownMode : .auto) { setMode($0) }
                note("Cutout follows the object. The others crop the photo into a shape.")
            }
        case .border:
            section("BORDER", value: "\(Int(current.style.borderWidth)) pt") {
                Slider(value: binding(\.borderWidth), in: StickerStyle.borderRange, step: 1) { editing in if !editing { commit() } }
                    .tint(.white)
                    .accessibilityLabel("Border width")
                Text("COLOUR").swissLabel(onDark: true).padding(.top, Theme.Space.s8)
                HStack(spacing: 12) {
                    ForEach(StickerStyle.borderColors, id: \.self) { hex in
                        Button { update { $0.borderColor = hex } } label: {
                            Circle().fill(Color(hex: hex)).frame(width: 32, height: 32)
                                .overlay(Circle().stroke(current.style.borderColor == hex ? Theme.snapBlue : .white.opacity(0.25),
                                                         lineWidth: current.style.borderColor == hex ? 3 : 1))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Border colour \(hex)")
                    }
                }
                Toggle("Smooth edge", isOn: Binding(get: { current.style.smoothEdge }, set: { v in update { $0.smoothEdge = v } }))
                    .font(.footnote.weight(.medium)).foregroundStyle(.white)
                    .tint(Theme.snapBlue)
            }
        case .finish:
            section("FINISH") {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3), spacing: 10) {
                    ForEach(StickerFinish.allCases, id: \.self) { f in
                        let locked = f.isHolo && !holoUnlocked
                        Button { update { $0.finish = f } } label: {
                            HStack(spacing: 4) {
                                if locked { Image(systemName: "lock.fill").font(.system(size: 10)) }
                                Text(f.displayName).lineLimit(1).minimumScaleFactor(0.8)
                            }
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(current.style.finish == f ? .black : .white.opacity(locked ? 0.4 : 1))
                            .frame(maxWidth: .infinity, minHeight: 40)
                            .background(Capsule().fill(current.style.finish == f ? .white : .white.opacity(0.08)))
                            .overlay(Capsule().stroke(.white.opacity(locked || current.style.finish == f ? 0 : 0.3)))
                        }
                        .buttonStyle(.plain)
                        .disabled(locked)
                    }
                }
                if !holoUnlocked { note("Holo finishes unlock with goal badges, focus stamps or Seukku+.") }
            }
        case .text:
            section("WORDS", value: "\(current.style.text.count)/\(StickerStyle.textLimit)") {
                TextField("Add words, e.g. my blue mug ✿", text: Binding(
                    get: { current.style.text },
                    set: { v in current.style.text = String(v.prefix(StickerStyle.textLimit)) }))
                    .font(.handwritten(22))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 14).frame(minHeight: 48)
                    .background(RoundedRectangle(cornerRadius: 12).fill(.white.opacity(0.08)))
                    .focused($textFocused)
                    .submitLabel(.done)
                    .onSubmit { commit() }
                    .onChange(of: textFocused) { _, focused in if !focused { commit() } }
                if !current.style.text.isEmpty {
                    Button("Remove words") { update { $0.text = "" } }
                        .font(.footnote.weight(.semibold)).foregroundStyle(.white)
                }
            }
        case .adjust:
            section("ROTATE", value: "\(Int(current.style.rotation))°") {
                Slider(value: binding(\.rotation), in: StickerStyle.rotationRange, step: 1) { editing in if !editing { commit() } }
                    .tint(.white).accessibilityLabel("Rotation")
                HStack {
                    Text("SIZE").swissLabel(onDark: true)
                    Spacer()
                    Text("\(Int(current.style.scale * 100))%").font(.footnote.weight(.semibold)).foregroundStyle(.white)
                }
                .padding(.top, Theme.Space.s8)
                Slider(value: binding(\.scale), in: StickerStyle.scaleRange, step: 0.02) { editing in if !editing { commit() } }
                    .tint(.white).accessibilityLabel("Size")
            }
        }
    }

    private func section<C: View>(_ title: String, value: String? = nil, @ViewBuilder content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: Theme.Space.s12) {
            HStack {
                Text(title).swissLabel(onDark: true)
                Spacer()
                if let value { Text(value).font(.footnote.weight(.semibold)).foregroundStyle(.white).monospacedDigit() }
            }
            content()
        }
    }

    private func chips(_ items: [(String, StickerCutoutService.Mode)], selected: StickerCutoutService.Mode,
                       action: @escaping (StickerCutoutService.Mode) -> Void) -> some View {
        HStack(spacing: Theme.Space.s8) {
            ForEach(items, id: \.0) { title, mode in
                Button { action(mode) } label: {
                    Text(title).font(.footnote.weight(.semibold))
                        .foregroundStyle(mode == selected ? .black : .white)
                        .padding(.horizontal, 14).frame(minHeight: 36)
                        .background(Capsule().fill(mode == selected ? .white : .white.opacity(0.08)))
                }
                .buttonStyle(.plain)
                .disabled(isLifting)
            }
        }
    }

    private func note(_ text: String) -> some View {
        Text(text).font(.caption).foregroundStyle(.white.opacity(0.55))
    }

    private func iconButton(_ name: String, _ label: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) { Image(systemName: name).font(.system(size: 18)).frame(width: 32, height: 32) }
            .buttonStyle(.plain)
            .foregroundStyle(.white.opacity(enabled ? 1 : 0.35))
            .disabled(!enabled || isLifting)
            .accessibilityLabel(label)
    }

    /// What the current sticker actually is (Auto can fall back to a shape or paper), for highlighting chips.
    private var shownMode: StickerCutoutService.Mode {
        switch source.kind {
        case .shape(let s): .shape(s)
        case .document: .document
        case .person: current.mode == .auto ? .auto : .person
        case .subject: current.mode == .auto ? .auto : .subject
        }
    }

    private func isShape(_ mode: StickerCutoutService.Mode) -> Bool {
        if case .shape = mode { return true }
        return false
    }

    // MARK: State, undo

    /// Live binding for sliders: changes render right away, `commit()` makes the undo step when the finger lifts.
    private func binding(_ key: WritableKeyPath<StickerStyle, Double>) -> Binding<Double> {
        Binding(get: { current.style[keyPath: key] }, set: { current.style[keyPath: key] = $0 })
    }

    private func update(_ change: (inout StickerStyle) -> Void) {
        change(&current.style)
        commit()
    }

    private func commit() {
        guard current != history[position] else { return }
        history = Array(history.prefix(position + 1)) + [current]
        position = history.count - 1
    }

    private func step(_ by: Int) {
        let target = history[position + by]
        position += by
        if target.mode != current.mode {
            Task { await lift(target.mode, then: target.style, record: false) }
        } else {
            current = target
        }
    }

    private func setMode(_ mode: StickerCutoutService.Mode) {
        guard mode != current.mode else { return }
        Task { await lift(mode, then: current.style, record: true) }
    }

    /// Re-runs the on-device cutout for a different mode (the slow step), then re-styles.
    private func lift(_ mode: StickerCutoutService.Mode, then style: StickerStyle, record: Bool) async {
        isLifting = true
        defer { isLifting = false }
        guard let next = try? await StickerCutoutService().source(from: photo, options: .init(mode: mode)) else { return }
        source = next
        current = Snapshot(mode: mode, style: style)
        if record { commit() }
        render()
    }

    // MARK: Rendering

    private func render() {
        renderTask?.cancel()
        let source = source, style = current.style, font = Self.handwriting
        renderTask = Task {
            let image = await Task.detached(priority: .userInitiated) {
                StickerStyler.render(source, style: style, canvas: 640, textFont: font)
            }.value
            guard !Task.isCancelled else { return }
            preview = image
        }
    }

    private func finish() {
        isFinishing = true
        let source = source, style = current.style, font = Self.handwriting
        Task {
            let image = await Task.detached(priority: .userInitiated) {
                StickerStyler.render(source, style: style, canvas: 1024, textFont: font)
            }.value
            isFinishing = false
            if let image { onDone(image, source.kind, source.subjectCount) }
        }
    }
}

/// The transparency checkerboard behind the sticker.
struct Checkerboard: View {
    var body: some View {
        Canvas { ctx, size in
            let cell: CGFloat = 14
            ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(.white))
            for row in 0..<Int(size.height / cell) + 1 {
                for col in 0..<Int(size.width / cell) + 1 where (row + col) % 2 == 0 {
                    ctx.fill(Path(CGRect(x: CGFloat(col) * cell, y: CGFloat(row) * cell, width: cell, height: cell)),
                             with: .color(Color(white: 0.88)))
                }
            }
        }
    }
}
