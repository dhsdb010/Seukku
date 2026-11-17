import SwiftUI
import SeukkuKit

// D · Ruler (Figma "v0.6 Focus timer", frame "D · Ruler (sample)", component "Focus/Ruler band"):
// a black band of orange minute ticks you swipe under a fixed pointer, with a big orange time above.

enum RulerMetrics {
    static let pointsPerMinute: CGFloat = 11.6
    static let bandHeight: CGFloat = 76
    // Rows inside the band: numbers (centre y 14, ~16 tall) · 6 pt gap · ticks (tops at 28, bottoms at 54) · pointer.
    static let labelY: CGFloat = 14
    static let tickBottom: CGFloat = 54
}

/// The band. `value` is the minute under the pointer; it can be fractional so a running block glides.
struct RulerBand: View {
    var value: Double
    var color: Color = FocusFaceColor.orange
    /// false inside the compact band, which draws one frame around the ruler and its bottom row.
    var framed = true

    var body: some View {
        Canvas { ctx, size in
            let mid = size.width / 2
            let px = RulerMetrics.pointsPerMinute
            for m in 0...60 {
                let x = mid + (Double(m) - value) * px
                guard x > 4, x < size.width - 4 else { continue }
                let d = abs(x - mid) / mid
                let fade = max(0.12, 1 - d * d * 1.1)        // brightest at the pointer, fading to the ends
                let major = m % 5 == 0
                let h: CGFloat = major ? 26 : 16, w: CGFloat = major ? 2 : 1.5
                let rect = CGRect(x: x - w / 2, y: RulerMetrics.tickBottom - h, width: w, height: h)
                ctx.fill(Path(roundedRect: rect, cornerRadius: 1), with: .color(color.opacity(fade * (major ? 1 : 0.8))))
                if major, m > 0 {
                    ctx.draw(Text("\(m)").font(.system(size: 13, weight: .medium)).foregroundStyle(color.opacity(fade * 0.9)),
                             at: CGPoint(x: x, y: RulerMetrics.labelY))
                }
            }
            var tri = Path()
            tri.move(to: CGPoint(x: mid, y: 60))
            tri.addLine(to: CGPoint(x: mid + 6, y: 69))
            tri.addLine(to: CGPoint(x: mid - 6, y: 69))
            tri.closeSubpath()
            ctx.fill(tri, with: .color(color))
        }
        .frame(height: RulerMetrics.bandHeight)
        .background(RoundedRectangle(cornerRadius: 28, style: .continuous).fill(framed ? FocusFaceColor.deviceBlack : .clear))
        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
    }
}

/// D's compact band (Figma "D · Ruler band · compact"): the ruler, then "Start focus" and the time in one frame.
struct CompactRulerBand: View {
    @Binding var minutes: Int
    var starting = false
    var onStart: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            RulerBand(value: Double(minutes), framed: false)
                .rulerControl($minutes)
            HStack(alignment: .center) {
                Button(action: onStart) {
                    Text(starting ? "Starting…" : "Start focus")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(FocusFaceColor.orange)
                        .padding(.horizontal, 16).frame(height: 32)
                        .background(Capsule().fill(Color(hex: "3A2A20")))
                        .frame(minHeight: 44).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(starting)
                Spacer()
                Text("\(minutes):00")
                    .font(.focusNumber(30)).tracking(-0.3).monospacedDigit()
                    .foregroundStyle(FocusFaceColor.orange)
                    .contentTransition(.numericText())
                    .accessibilityLabel("\(minutes) minutes")
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 10)
        }
        .background(RoundedRectangle(cornerRadius: 28, style: .continuous).fill(FocusFaceColor.deviceBlack))
    }
}

/// Home → Focus: a half-sheet with the compact band. Start runs the block and opens the timer screen.
struct FocusQuickSheet: View {
    @Environment(AppModel.self) private var model
    @AppStorage(FocusStyle.defaultsKey, store: UserDefaults(suiteName: SharedStore.appGroupID))
    private var style: FocusStyle = .ruler
    @State private var minutes = 25
    @State private var starting = false
    @State private var reward = FocusReward.preferred
    var onStarted: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Focus").font(.headline).foregroundStyle(.white).accessibilityAddTraits(.isHeader)
            CompactRulerBand(minutes: $minutes, starting: starting) {
                starting = true
                Task {
                    await model.startFocus(minutes: minutes, style: style, reward: reward)
                    onStarted()
                }
            }
            .sensoryFeedback(.success, trigger: starting) { _, s in s }
            RewardPicker(selection: $reward, onDark: true)
            Text("Swipe to set the time. The sticker develops while you focus.")
                .font(.footnote).foregroundStyle(.white.opacity(0.6))
        }
        .padding(.horizontal, MTA.margin)
        .padding(.top, 24)
        .frame(maxHeight: .infinity, alignment: .top)
        .presentationDetents([.height(310)])
        .presentationBackground(.black)
        .presentationDragIndicator(.visible)
    }
}

/// Swipe the band to set minutes, with the same haptics as the knobs (rulebook §11.1):
/// a tick each minute, a firmer one every 5, a rigid stop at 1 and 60.
struct RulerControl: ViewModifier {
    var minutes: Binding<Int>
    /// 0 on the set screen; the running screen needs a real swipe so a tap can't change the time.
    var dragThreshold: CGFloat = 0
    var onCommit: (() -> Void)? = nil
    @State private var start: Int?

    func body(content: Content) -> some View {
        content
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: max(1, dragThreshold))
                    .onChanged { v in
                        let from = start ?? minutes.wrappedValue
                        start = from
                        minutes.wrappedValue = FocusDial.minutes(rulerStart: from, dragX: v.translation.width,
                                                                 pointsPerMinute: RulerMetrics.pointsPerMinute)
                    }
                    .onEnded { _ in
                        start = nil
                        onCommit?()
                    }
            )
            .sensoryFeedback(trigger: minutes.wrappedValue) { old, new -> SensoryFeedback? in
                guard start != nil || dragThreshold == 0 else { return nil }
                switch FocusDial.tick(from: old, to: new) {
                case .none: return nil
                case .minute: return .selection
                case .fiveMinute: return .impact(weight: .medium)
                case .endStop: return .impact(flexibility: .rigid, intensity: 1)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Focus time")
            .accessibilityValue("\(minutes.wrappedValue) minutes")
            .accessibilityHint("Swipe up or down to change")
            .accessibilityAdjustableAction { direction in
                switch direction {
                case .increment: minutes.wrappedValue = FocusDial.clamp(minutes.wrappedValue + 1)
                case .decrement: minutes.wrappedValue = FocusDial.clamp(minutes.wrappedValue - 1)
                @unknown default: break
                }
                onCommit?()
            }
    }
}

extension View {
    func rulerControl(_ minutes: Binding<Int>, dragThreshold: CGFloat = 0, onCommit: (() -> Void)? = nil) -> some View {
        modifier(RulerControl(minutes: minutes, dragThreshold: dragThreshold, onCommit: onCommit))
    }
}

/// Big orange time, its unit, the band, and the hint, all on the centre axis.
struct RulerFace: View {
    var timeText: String
    var bandValue: Double
    var minutes: Binding<Int>
    var dragThreshold: CGFloat = 0
    var hint: String?
    var onCommit: (() -> Void)? = nil

    var body: some View {
        VStack(spacing: 0) {
            Text(timeText)
                .font(.focusNumber(88)).tracking(-0.88).monospacedDigit()
                .foregroundStyle(FocusFaceColor.orange)
                .contentTransition(.numericText())
                .lineLimit(1).minimumScaleFactor(0.6)
            Text("MIN : SEC").swissLabel().padding(.top, Theme.Space.s4)
            RulerBand(value: bandValue)
                .rulerControl(minutes, dragThreshold: dragThreshold, onCommit: onCommit)
                .padding(.top, Theme.Space.s32)
            if let hint {
                Text(hint).font(.footnote).foregroundStyle(Theme.inkMuted)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, Theme.Space.s16)
            }
        }
        .frame(maxWidth: .infinity)
    }
}
