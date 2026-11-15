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
    var now: Date = .now

    var body: some View {
        GeometryReader { geo in
            let s = geo.size.width / SafeZones.referenceSize.width
            ZStack(alignment: .topLeading) {
                WallpaperView(template: model.template, s: s)
                ForEach(model.board.layers) { layer in
                    CanvasLayerView(layer: layer, canvasSize: geo.size, s: s,
                                    isSelected: selection?.wrappedValue == layer.id,
                                    selection: selection)
                }
                if showsSystemLayer { systemLayer(s: s, width: geo.size.width) }
                if showsSafeZones { safeZones(size: geo.size, s: s) }
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .clipped()
            .contentShape(Rectangle())
            .onTapGesture { selection?.wrappedValue = nil }
        }
        .aspectRatio(SafeZones.referenceSize.width / SafeZones.referenceSize.height, contentMode: .fit)
    }

    @ViewBuilder private func systemLayer(s: CGFloat, width: CGFloat) -> some View {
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
                CountdownBannerView(title: c.title, targetDate: c.targetDate, startDate: c.startDate, sticker: .mug, now: now, live: false)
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
        ForEach(SafeZone.allCases, id: \.self) { zone in
            let r = SafeZones.rect(for: zone)
            RoundedRectangle(cornerRadius: 10 * s)
                .fill(.white.opacity(0.08))
                .overlay(RoundedRectangle(cornerRadius: 10 * s).stroke(.white.opacity(0.9), style: StrokeStyle(lineWidth: 1.5, dash: [6, 4])))
                .overlay(alignment: .topLeading) {
                    Text(zone.title)
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(Theme.ink)
                        .padding(.horizontal, 6).padding(.vertical, 2)
                        .background(RoundedRectangle(cornerRadius: 6).fill(.white.opacity(0.92)))
                        .offset(x: 6, y: -8)
                }
                .frame(width: r.width * size.width, height: r.height * size.height)
                .offset(x: r.minX * size.width, y: r.minY * size.height)
                .allowsHitTesting(false)
        }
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

    @GestureState private var drag: CGSize = .zero
    @GestureState private var pinch: CGFloat = 1
    @GestureState private var twist: Angle = .zero

    private var baseWidth: CGFloat { layer.width * canvasSize.width }

    var body: some View {
        content
            .scaleEffect(layer.scale * pinch)
            .rotationEffect(.degrees(layer.rotationDegrees) + twist)
            .overlay { if isSelected { selectionChrome } }
            .position(x: layer.center.x * canvasSize.width + drag.width,
                      y: layer.center.y * canvasSize.height + drag.height)
            .gesture(selection == nil ? nil : editGesture)
            .onTapGesture { selection?.wrappedValue = layer.id }
            .accessibilityLabel(accessibilityName)
    }

    @ViewBuilder private var content: some View {
        switch layer.kind {
        case .starter(let kind, let tint):
            StickerView(kind, tint: Theme.tint(tint)).frame(width: baseWidth, height: baseWidth)
        case .collected(let id):
            if let image = UIImage(contentsOfFile: SharedStore.shared.stickerURL(id).path) {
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

    private var selectionChrome: some View {
        GeometryReader { g in
            let r = CGRect(origin: .zero, size: g.size).insetBy(dx: -4, dy: -4)
            ZStack(alignment: .topLeading) {
                Rectangle().stroke(Theme.accentPink, lineWidth: 2).frame(width: r.width, height: r.height).offset(x: r.minX, y: r.minY)
                ForEach(0..<4, id: \.self) { i in
                    Circle().fill(.white).overlay(Circle().stroke(Theme.accentPink, lineWidth: 2)).frame(width: 12, height: 12)
                        .offset(x: (i % 2 == 0 ? r.minX : r.maxX) - 6, y: (i < 2 ? r.minY : r.maxY) - 6)
                }
                Circle().fill(Theme.accentPink).frame(width: 14, height: 14).offset(x: r.midX - 7, y: r.minY - 26)
            }
        }
        .allowsHitTesting(false)
    }

    private var editGesture: some Gesture {
        let dragG = DragGesture(minimumDistance: 2)
            .updating($drag) { v, state, _ in state = v.translation }
            .onEnded { v in
                update { l in
                    l.center.x = min(1, max(0, l.center.x + v.translation.width / canvasSize.width))
                    l.center.y = min(1, max(0, l.center.y + v.translation.height / canvasSize.height))
                }
            }
        let pinchG = MagnifyGesture()
            .updating($pinch) { v, state, _ in state = v.magnification }
            .onEnded { v in update { $0.scale = min(4, max(0.3, $0.scale * v.magnification)) } }
        let rotateG = RotateGesture()
            .updating($twist) { v, state, _ in state = v.rotation }
            .onEnded { v in update { $0.rotationDegrees += v.rotation.degrees } }
        return dragG.simultaneously(with: pinchG.simultaneously(with: rotateG))
    }

    private func update(_ change: (inout CanvasLayer) -> Void) {
        guard let i = model.board.layers.firstIndex(where: { $0.id == layer.id }) else { return }
        selection?.wrappedValue = layer.id
        change(&model.board.layers[i])
    }

    private var accessibilityName: String {
        switch layer.kind {
        case .starter(let k, _): "\(k.rawValue) sticker"
        case .collected: "Daily Snap sticker"
        case .word(let t): "Word: \(t)"
        case .tape: "Washi tape"
        case .photo(_, let c): "Photo frame, \(c)"
        }
    }
}
