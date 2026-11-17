import SwiftUI
import SeukkuKit

/// The composite Lock Screen preview (Figma component `Lock Screen/Exam Week`).
/// Wallpaper layer = template background + canvas layers (this is what gets rendered to the wallpaper PNG).
/// System layer = clock, widgets and Live Activity, drawn only as a preview / placement guide.
struct LockScreenView: View {
    @Environment(AppModel.self) private var model
    var showsSystemLayer = true
    var showsSafeZones = false
    /// When non-nil the canvas is editable and this tracks the selected layer.
    var selection: Binding<UUID?>? = nil
    /// Set while a sticker is being dragged; zone labels only appear then (quiet canvas otherwise).
    var isDragging: Binding<Bool>? = nil
    /// Fixed time (snapshots). Nil = live: the preview clock ticks every minute.
    var now: Date? = nil

    var body: some View {
        GeometryReader { geo in
            let s = geo.size.width / SafeZones.referenceSize.width
            ZStack(alignment: .topLeading) {
                WallpaperView(template: model.template, s: s)
                    // Tapping empty wallpaper deselects (editable canvas only). Lives on the background,
                    // not the container, so it never competes with a sticker's own gestures.
                    .contentShape(Rectangle())
                    .gesture(selection == nil ? nil : TapGesture().onEnded { selection?.wrappedValue = nil })
                ForEach(model.board.layers) { layer in
                    CanvasLayerView(layer: layer, canvasSize: geo.size, s: s,
                                    isSelected: selection?.wrappedValue == layer.id,
                                    selection: selection, isDragging: isDragging)
                }
                if showsSystemLayer {
                    if let now {
                        systemLayer(s: s, width: geo.size.width, now: now)
                    } else {
                        TimelineView(.everyMinute) { ctx in systemLayer(s: s, width: geo.size.width, now: ctx.date) }
                    }
                }
                if showsSafeZones { safeZones(size: geo.size, s: s) }
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .clipped()
        }
        .aspectRatio(SafeZones.referenceSize.width / SafeZones.referenceSize.height, contentMode: .fit)
    }

    @ViewBuilder private func systemLayer(s: CGFloat, width: CGFloat, now: Date) -> some View {
        let c = model.countdown
        VStack(spacing: 0) {
            Text(model.showsInlineDate
                 ? "\(now.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day())) · \(c.dLabel(from: now))"
                 : now.formatted(.dateTime.weekday(.wide).month(.wide).day()))
                .font(.system(size: 16 * s, weight: .semibold))
                .foregroundStyle(.white.opacity(0.9))
                .padding(.top, 62 * s)
            Text(now.formatted(.dateTime.hour(.defaultDigits(amPM: .omitted)).minute()))
                .font(.numeral(104 * s))
                .foregroundStyle(.white.opacity(0.95))
                .padding(.top, -2 * s)
            HStack(spacing: 12) {
                if model.showsCountdownRing {
                    CountdownRingView(value: c.dLabel(from: now), label: c.category.title.uppercased(), progress: c.progress(at: now))
                }
                RectWidgetView(header: nextEventHeader(model.nextEvent)) { NextEventLines(event: model.nextEvent) }
                CountdownRingView(value: "\(model.snapStreak)", label: "SNAPS", progress: Double(model.snapStreak % 7) / 7)
            }
            .frame(width: 326)
            .scaledDesign(s, size: CGSize(width: 326, height: 72))
            .padding(.top, 8 * s)
            Spacer(minLength: 0)
            if model.showsLiveActivity {
                CountdownBannerView(title: c.title, targetDate: c.targetDate, startDate: c.startDate, sticker: .mug, now: now)
                    .frame(width: 370, height: 96)
                    .background(RoundedRectangle(cornerRadius: 24).fill(Theme.paper))
                    .scaledDesign(s, size: CGSize(width: 370, height: 96))
            }
            HStack {
                Circle().fill(.black.opacity(0.28)).frame(width: 50 * s, height: 50 * s)
                Spacer()
                Circle().fill(.black.opacity(0.28)).frame(width: 50 * s, height: 50 * s)
            }
            .padding(.horizontal, 46 * s)
            .padding(.top, 20 * s)
            Capsule().fill(.white.opacity(0.9)).frame(width: 140 * s, height: 5 * s).padding(.top, 16 * s).padding(.bottom, 11 * s)
        }
        .frame(width: width)
        .allowsHitTesting(false)
    }

    @ViewBuilder private func safeZones(size: CGSize, s: CGFloat) -> some View {
        let showLabels = isDragging?.wrappedValue ?? false
        ForEach(SafeZone.allCases, id: \.self) { zone in
            let r = SafeZones.rect(for: zone)
            RoundedRectangle(cornerRadius: 8 * s)
                .stroke(.white.opacity(0.55), style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
                .overlay(alignment: .topLeading) {
                    if showLabels {
                        Text(zone.title)
                            .font(.system(size: 9, weight: .semibold))
                            .foregroundStyle(Theme.ink)
                            .padding(.horizontal, 6).padding(.vertical, 2)
                            .background(RoundedRectangle(cornerRadius: 6).fill(.white.opacity(0.92)))
                            .offset(x: 6, y: -8)
                            .transition(.opacity)
                    }
                }
                .frame(width: r.width * size.width, height: r.height * size.height)
                .offset(x: r.minX * size.width, y: r.minY * size.height)
                .allowsHitTesting(false)
        }
        .animation(.easeOut(duration: 0.15), value: showLabels)
    }
}

/// Template background: gradient + optional grid paper.
struct WallpaperView: View {
    var template: Template
    var s: CGFloat

    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(hex: template.gradient.0), Color(hex: template.gradient.1)], startPoint: .top, endPoint: .bottom)
            if template.showsGrid {
                Canvas { ctx, size in
                    let step = 24 * s
                    var x = 21 * s
                    while x < size.width { ctx.fill(Path(CGRect(x: x, y: 0, width: 1, height: size.height)), with: .color(.white.opacity(0.18))); x += step }
                    var y = 12 * s
                    while y < size.height { ctx.fill(Path(CGRect(x: 0, y: y, width: size.width, height: 1)), with: .color(.white.opacity(0.18))); y += step }
                }
            }
        }
    }
}

/// One canvas item. Editable (drag / pinch / rotate) when a selection binding is provided.
struct CanvasLayerView: View {
    @Environment(AppModel.self) private var model
    var layer: CanvasLayer
    var canvasSize: CGSize
    var s: CGFloat
    var isSelected: Bool
    var selection: Binding<UUID?>?
    var isDragging: Binding<Bool>? = nil

    @GestureState private var drag: CGSize = .zero
    @GestureState private var pinch: CGFloat = 1
    @GestureState private var twist: Angle = .zero

    private var baseWidth: CGFloat { layer.width * canvasSize.width }

    var body: some View {
        let scale = layer.scale * pinch
        content
            .scaleEffect(scale)
            // The chrome sits outside scaleEffect (so handles keep their size) but inside
            // rotationEffect (so the box turns with the sticker); it scales its own frame instead.
            .overlay { if isSelected { selectionChrome(scale: scale) } }
            .rotationEffect(.degrees(layer.rotationDegrees) + twist)
            .position(x: layer.center.x * canvasSize.width + drag.width,
                      y: layer.center.y * canvasSize.height + drag.height)
            // Gestures only on the editable canvas, so read-only previews pass taps through.
            .gesture(selection == nil ? nil : dragGesture)
            .simultaneousGesture(selection == nil ? nil : pinchGesture)
            .simultaneousGesture(selection == nil ? nil : rotateGesture)
            .simultaneousGesture(selection == nil ? nil : TapGesture().onEnded { selection?.wrappedValue = layer.id })
            .accessibilityLabel(layer.kind.displayName)
            // GestureState resets on cancel too, so this also clears the flag when a drag is interrupted.
            .onChange(of: drag == .zero) { _, idle in if idle { isDragging?.wrappedValue = false } }
    }

    @ViewBuilder private var content: some View {
        switch layer.kind {
        case .starter(let kind, let tint):
            StickerView(kind, tint: Theme.tint(tint)).frame(width: baseWidth, height: baseWidth)
        case .collected(let id):
            if let image = model.stickerImage(id) {
                Image(uiImage: image).resizable().scaledToFit().frame(width: baseWidth)
            } else {
                StickerView(.mug, tint: Theme.snapBlue).frame(width: baseWidth, height: baseWidth)
            }
        case .word(let text):
            WordStickerView(text, size: 22 * s)
        case .tape(let tint):
            TapeShape().fill(Theme.tint(tint).opacity(0.85)).frame(width: baseWidth, height: baseWidth * 0.2)
        case .photo(_, let caption):
            VStack(spacing: 8 * s) {
                LinearGradient(colors: [Theme.sky, Theme.mint], startPoint: .topLeading, endPoint: .bottomTrailing)
                    .frame(width: baseWidth - 20 * s, height: baseWidth - 20 * s)
                    .overlay {
                        if selection != nil {
                            Label("Add photo", systemImage: "photo.badge.plus").font(.system(size: 11 * s, weight: .semibold)).foregroundStyle(.white)
                        }
                    }
                Text(caption).font(.handwritten(18 * s)).foregroundStyle(Theme.ink)
            }
            .padding([.horizontal, .top], 10 * s)
            .padding(.bottom, 12 * s)
            .background(Color.white)
            .shadow(color: .black.opacity(0.2), radius: 5, y: 4)
        }
    }

    /// Unit rect of the visible artwork inside the layer's frame (starter stickers have empty margins).
    private var visibleUnitRect: CGRect {
        guard case .starter(let kind, _) = layer.kind else { return CGRect(x: 0, y: 0, width: 1, height: 1) }
        // StickerView insets the shape by its outline (6/96 of the width) on each side.
        let pad: CGFloat = 6.0 / 96.0, inner = 1 - 2 * pad, b = kind.visibleBounds
        return CGRect(x: pad + b.minX * inner, y: pad + b.minY * inner, width: b.width * inner, height: b.height * inner)
    }

    /// Outline + four corner dots, fitted to the visible sticker. Rotation is two-finger, so no rotate handle.
    private func selectionChrome(scale: CGFloat) -> some View {
        GeometryReader { g in
            let u = visibleUnitRect
            let w = u.width * g.size.width * scale, h = u.height * g.size.height * scale
            let cx = (u.midX - 0.5) * g.size.width * scale + g.size.width / 2
            let cy = (u.midY - 0.5) * g.size.height * scale + g.size.height / 2
            let r = CGRect(x: cx - w / 2, y: cy - h / 2, width: w, height: h).insetBy(dx: -6, dy: -6)
            ZStack(alignment: .topLeading) {
                Rectangle().stroke(Theme.accentPink, lineWidth: 1.5).frame(width: r.width, height: r.height).offset(x: r.minX, y: r.minY)
                ForEach(0..<4, id: \.self) { i in
                    Circle().fill(.white).overlay(Circle().stroke(Theme.accentPink, lineWidth: 1.5)).frame(width: 10, height: 10)
                        .offset(x: (i % 2 == 0 ? r.minX : r.maxX) - 5, y: (i < 2 ? r.minY : r.maxY) - 5)
                }
            }
        }
        .allowsHitTesting(false)
    }

    private var dragGesture: some Gesture {
        DragGesture(minimumDistance: 2)
            .updating($drag) { v, state, _ in state = v.translation }
            .onChanged { _ in
                if selection?.wrappedValue != layer.id { selection?.wrappedValue = layer.id }
                if isDragging?.wrappedValue == false { isDragging?.wrappedValue = true }
            }
            .onEnded { v in
                isDragging?.wrappedValue = false
                update { l in
                    l.center.x = min(1, max(0, l.center.x + v.translation.width / canvasSize.width))
                    l.center.y = min(1, max(0, l.center.y + v.translation.height / canvasSize.height))
                }
            }
    }

    private var pinchGesture: some Gesture {
        MagnifyGesture()
            .updating($pinch) { v, state, _ in state = v.magnification }
            .onEnded { v in update { $0.scale = min(4, max(0.3, $0.scale * v.magnification)) } }
    }

    private var rotateGesture: some Gesture {
        RotateGesture()
            .updating($twist) { v, state, _ in state = v.rotation }
            .onEnded { v in update { $0.rotationDegrees += v.rotation.degrees } }
    }

    private func update(_ change: (inout CanvasLayer) -> Void) {
        guard let i = model.board.layers.firstIndex(where: { $0.id == layer.id }) else { return }
        selection?.wrappedValue = layer.id
        change(&model.board.layers[i])
    }
}
