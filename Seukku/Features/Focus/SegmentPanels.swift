import SwiftUI
import SeukkuKit

// C2 · Segment + control panels (Figma "v0.6 Focus timer", frame "C2 · Segment + control panels",
// design/FOCUS_TIMER.md §8), and C's landscape display while a block runs (frame "C · Segment — StandBy").

private enum PanelColor {
    static let panel = Color(hex: "E9E8E4")
    static let recess = Color(hex: "1A1A1A")
    static let soft = Color(hex: "404040")
    static let blue = Color(hex: "0050EA")
    static let knobGreen = Color(hex: "1F8F3A")
    static let knobGreenDeep = Color(hex: "0E5F22")
}

/// What C2's knob changes, picked with the mode slide.
enum SegmentMode: Int, CaseIterable {
    case bright, time, color

    var title: String { ["BRIGHT", "TIME", "COLOR"][rawValue] }
    var icon: String { ["sun.max", "clock", "circle.lefthalf.filled"][rawValue] }
    var knobCaption: String { ["BRIGHT · 0 → 100%", "TIME · 0 → 1 h", "COLOR · 4 steps"][rawValue] }
}

/// Panel 1 (mode slide + 0→1 knob) and Panel 2 (MIN +1 / HOUR +1).
struct SegmentControlPanels: View {
    @Binding var minutes: Int
    @Binding var colorIndex: Int
    @Binding var brightness: Double
    @State private var mode = SegmentMode.time
    @State private var presses = 0

    var body: some View {
        VStack(spacing: 12) {
            modePanel
            buttonsPanel
        }
    }

    // MARK: Panel 1

    private var modePanel: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 8) {
                Text("MODE").font(.system(size: 10, weight: .bold)).tracking(1)
                ModeSlide(mode: $mode)
                Text("Slide to choose what the knob sets.")
                    .font(.system(size: 12)).foregroundStyle(PanelColor.soft)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(width: 156)

            Spacer(minLength: 0)

            VStack(spacing: 4) {
                GreenKnob(fraction: knobFraction)
                    .focusKnob(knobValue, mapping: .sweep)
                    .accessibilityLabel(mode == .time ? "Focus time" : mode == .bright ? "Brightness" : "Colour")
                    .frame(width: 128, height: 128)
                Text(mode.knobCaption).font(.system(size: 9, weight: .bold)).tracking(0.5)
            }
        }
        .foregroundStyle(.black)
        .padding(.horizontal, 20).padding(.vertical, 16)
        .background(panelShape)
    }

    /// The knob always turns 0 → 60 under the hood; each mode maps that to its own value.
    private var knobValue: Binding<Int> {
        switch mode {
        case .time:
            Binding(get: { min(60, minutes) }, set: { minutes = $0 })
        case .bright:
            Binding(get: { max(1, Int((brightness * 60).rounded())) },
                    set: { brightness = max(SegmentLook.minBrightness, Double($0) / 60) })
        case .color:
            // Snaps to 4 stops, so the knob ticks firmly at each colour.
            Binding(get: { [1, 20, 40, 60][colorIndex] },
                    set: { colorIndex = max(0, min(3, Int((Double($0) / 20).rounded()))) })
        }
    }

    private var knobFraction: Double { Double(knobValue.wrappedValue) / 60 }

    // MARK: Panel 2

    private var buttonsPanel: some View {
        HStack(spacing: 12) {
            VStack(spacing: 4) {
                HStack(spacing: 28) {
                    roundButton("+", label: "Add 1 minute") { minutes = FocusDial.clampSession(minutes + 1) }
                    roundButton("++", label: "Add 1 hour") { minutes = FocusDial.clampSession(minutes + 60) }
                }
                .padding(.horizontal, 14).padding(.vertical, 6)
                .background(Capsule().fill(PanelColor.recess))
                HStack(spacing: 28) {
                    Text("MIN +1").frame(width: 60)
                    Text("HOUR +1").frame(width: 60)
                }
                .font(.system(size: 9, weight: .bold))
            }
            Text("Press: +1 min or +1 hour, up to 2 h. Hold to repeat, with a tick each step.")
                .font(.system(size: 12)).foregroundStyle(PanelColor.soft)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .foregroundStyle(.black)
        .padding(.horizontal, 20).padding(.vertical, 12)
        .background(panelShape)
        .sensoryFeedback(.selection, trigger: presses)
    }

    private func roundButton(_ glyph: String, label: String, action: @escaping () -> Void) -> some View {
        Button { action(); presses += 1 } label: {
            Text(glyph).font(.system(size: 24, weight: .medium)).foregroundStyle(.white)
                .frame(width: 60, height: 60)
                .background(Circle().fill(LinearGradient(colors: [Color(hex: "3A3A3A"), Color(hex: "202020")], startPoint: .top, endPoint: .bottom)))
                .overlay(Circle().stroke(.white.opacity(0.08), lineWidth: 1))
        }
        .buttonStyle(.plain)
        .buttonRepeatBehavior(.enabled)
        .disabled(minutes >= FocusDial.sessionRange.upperBound)
        .accessibilityLabel(label)
        .accessibilityValue("\(minutes) minutes")
    }

    private var panelShape: some View {
        RoundedRectangle(cornerRadius: 22, style: .continuous).fill(PanelColor.panel)
            .shadow(color: .black.opacity(0.08), radius: 6, y: 3)
    }
}

/// A 3-detent hardware slide: drag the thumb or tap a stop.
private struct ModeSlide: View {
    @Binding var mode: SegmentMode
    private let width: CGFloat = 156, detentGap: CGFloat = 52

    var body: some View {
        VStack(spacing: 6) {
            ZStack(alignment: .leading) {
                Capsule().fill(PanelColor.recess)
                HStack(spacing: 0) {
                    ForEach(SegmentMode.allCases, id: \.self) { _ in
                        Capsule().fill(.white.opacity(0.5)).frame(width: 2, height: 14).frame(width: detentGap)
                    }
                }
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(LinearGradient(colors: [Color(hex: "4A4A4A"), Color(hex: "2A2A2A")], startPoint: .top, endPoint: .bottom))
                    .overlay(Capsule().fill(.white).frame(width: 2, height: 14))
                    .frame(width: 44, height: 36)
                    .offset(x: CGFloat(mode.rawValue) * detentGap + (detentGap - 44) / 2)
                    .animation(.snappy(duration: 0.18), value: mode)
            }
            .frame(width: width, height: 44)
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0).onChanged { v in
                let i = Int((v.location.x / detentGap).rounded(.down))
                if let m = SegmentMode(rawValue: max(0, min(2, i))), m != mode { mode = m }
            })

            HStack(spacing: 0) {
                ForEach(SegmentMode.allCases, id: \.self) { m in
                    Button { mode = m } label: {
                        VStack(spacing: 3) {
                            Circle().fill(m == mode ? PanelColor.blue : .black).frame(width: 5, height: 5)
                            Text(m.title).font(.system(size: 9, weight: .bold))
                            Image(systemName: m.icon).font(.system(size: 13))
                        }
                        .frame(width: detentGap).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(m.title.capitalized)
                    .accessibilityAddTraits(m == mode ? .isSelected : [])
                }
            }
        }
        .sensoryFeedback(.impact(weight: .medium), trigger: mode)
    }
}

/// C2's small green knob on a 270° 0 → 1 scale.
private struct GreenKnob: View {
    var fraction: Double

    var body: some View {
        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height)
            let k = side / 128
            let c = CGPoint(x: geo.size.width / 2, y: geo.size.height / 2)
            ZStack {
                ForEach(0...20, id: \.self) { i in
                    let major = i % 10 == 0
                    let len = (major ? 9 : 5) * k
                    Capsule().fill(.black.opacity(major ? 1 : 0.55))
                        .frame(width: major ? 2 : 1, height: len)
                        .offset(y: -(62 * k - len / 2))
                        .rotationEffect(.degrees(Double(i) / 20 * 270 - 135))
                }
                ForEach([(0, -135.0), (1, 135.0)], id: \.0) { label, deg in
                    let a = deg * .pi / 180
                    Text("\(label)").font(.system(size: 11 * k, weight: .bold))
                        .position(x: c.x + 60 * k * sin(a), y: c.y - 60 * k * cos(a) + 12 * k)
                }
                Circle()
                    .fill(RadialGradient(colors: [PanelColor.knobGreen, PanelColor.knobGreenDeep], center: .center, startRadius: 0, endRadius: 40 * k))
                    .overlay(
                        ForEach(0..<36, id: \.self) { i in   // knurled edge
                            Capsule().fill(.black.opacity(0.18)).frame(width: 1, height: 6 * k)
                                .offset(y: -(37 * k)).rotationEffect(.degrees(Double(i) * 10))
                        }
                    )
                    .shadow(color: .black.opacity(0.3), radius: 6 * k, y: 4 * k)
                    .frame(width: 84 * k, height: 84 * k)
                Circle().fill(.white).frame(width: 10 * k, height: 10 * k)
                    .offset(y: -28 * k)
                    .rotationEffect(.degrees(fraction * 270 - 135))
                    .animation(.easeOut(duration: 0.12), value: fraction)
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .aspectRatio(1, contentMode: .fit)
    }
}

// MARK: - Running: landscape, the whole screen is the display

/// While a Segment block runs the phone turns sideways and the display fills the screen (no knob).
struct SegmentLandscapeView: View {
    var session: FocusSession
    var now: Date
    var color: Color
    var brightness: Double

    var body: some View {
        GeometryReader { g in
            let clock = SegmentClock.text(seconds: session.remaining(at: now))
            let size = SegmentDigits.size
            let scale = min((g.size.width - 144) / size.width, g.size.height * 0.62 / size.height)   // 72 pt each side clears the Dynamic Island
            ZStack {
                SegmentDigits(text: clock.text, color: color, brightness: brightness)
                    .frame(width: size.width, height: size.height)
                    .scaleEffect(scale)
                    .frame(width: size.width * scale, height: size.height * scale)
                    .position(x: g.size.width / 2, y: g.size.height * 0.44)
                    .accessibilityLabel("\(FocusSession.clockText(session.remaining(at: now))) left")

                HStack {
                    Text("FOCUS")
                    Spacer()
                    Text("\(clock.unit.rawValue) · ENDS \(session.endDate.formatted(date: .omitted, time: .shortened).uppercased())")
                }
                .font(.system(size: 12, weight: .bold)).tracking(1)
                .foregroundStyle(color.opacity(0.75 * max(0.5, brightness)))
                .padding(.horizontal, 72)
                .frame(maxHeight: .infinity, alignment: .bottom)
                .padding(.bottom, 20)
            }
        }
        .background(Color.black)
    }
}

/// Shows its content in landscape inside the portrait-only app: the content is laid out sideways and
/// turned a quarter turn to match how the phone is held. The app itself never rotates, so the screens
/// underneath (Home) keep their portrait layout.
struct Sideways<Content: View>: View {
    var enabled: Bool
    @ViewBuilder var content: Content
    @State private var angle: Double = 90   // phone turned left (top of the phone on the left)

    var body: some View {
        if enabled {
            GeometryReader { g in
                content
                    .frame(width: g.size.height, height: g.size.width)
                    .rotationEffect(.degrees(angle))
                    .frame(width: g.size.width, height: g.size.height)
                    .animation(.easeInOut(duration: 0.3), value: angle)
            }
            .ignoresSafeArea()
            .onAppear {
                UIDevice.current.beginGeneratingDeviceOrientationNotifications()
                follow(UIDevice.current.orientation)
            }
            .onDisappear { UIDevice.current.endGeneratingDeviceOrientationNotifications() }
            .onReceive(NotificationCenter.default.publisher(for: UIDevice.orientationDidChangeNotification)) { _ in
                follow(UIDevice.current.orientation)
            }
        } else {
            content
        }
    }

    /// Flat or portrait keeps the last landscape side.
    private func follow(_ o: UIDeviceOrientation) {
        switch o {
        case .landscapeLeft: angle = 90
        case .landscapeRight: angle = -90
        default: break
        }
    }
}
