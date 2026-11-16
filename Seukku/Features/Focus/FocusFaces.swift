import SwiftUI
import SeukkuKit

// The three focus faces (Figma page "v0.6 Focus timer"): A disc, B square clock, C segment display.
// Faces only draw. Turning is handled by `KnobControl`, so all three share the same haptics and rules.

enum FocusFaceColor {
    static let orange = Color(hex: "FF6B00")
    static let orangeDeep = Color(hex: "E25A00")
    static let segmentGreen = Color(hex: "4CF08A")
    static let deviceBlack = Color(hex: "1A1A1A")
    static let displayBlack = Color(hex: "050505")
}

// MARK: - Knob control (shared)

/// Makes any face a knob. `.fullTurn`: one turn = 60 min (A, B). `.sweep`: a 270° knob from 0 to 60 (C).
/// Haptics follow rulebook §11.1 and only play while a finger turns it.
struct KnobControl: ViewModifier {
    enum Mapping { case fullTurn, sweep }

    var minutes: Binding<Int>?
    var mapping: Mapping = .fullTurn
    /// 0 on the set screen (a touch sets the time). The running screen needs a real turn, so a tap
    /// can't change the time by accident; taps there show the controls instead.
    var dragThreshold: CGFloat = 0
    /// Called when the finger lifts (and after a VoiceOver adjust), so the caller can save the new time.
    var onCommit: (() -> Void)? = nil

    @State private var size: CGSize = .zero
    @State private var isTurning = false

    func body(content: Content) -> some View {
        content
            .background(GeometryReader { g in Color.clear.onAppear { size = g.size }.onChange(of: g.size) { _, s in size = s } })
            .contentShape(Rectangle())
            .gesture(drag)
            .sensoryFeedback(trigger: minutes?.wrappedValue ?? 0) { old, new -> SensoryFeedback? in
                guard isTurning || dragThreshold == 0 else { return nil }
                switch FocusDial.tick(from: old, to: new) {
                case .none: return nil
                case .minute: return .selection
                case .fiveMinute: return .impact(weight: .medium)
                case .endStop: return .impact(flexibility: .rigid, intensity: 1)
                }
            }
            .accessibilityElement(children: .ignore)
            .modifier(Adjustable(minutes: minutes, onCommit: onCommit))
    }

    private var drag: some Gesture {
        DragGesture(minimumDistance: dragThreshold)
            .onChanged { value in
                guard let minutes else { return }
                let dx = value.location.x - size.width / 2, dy = value.location.y - size.height / 2
                guard dx * dx + dy * dy > 16 * 16 else { return }   // the very centre has no stable angle
                isTurning = true
                let angle = FocusDial.angle(dx: dx, dy: dy)
                minutes.wrappedValue = switch mapping {
                case .fullTurn: FocusDial.minutes(forAngle: angle, previous: minutes.wrappedValue)
                case .sweep: FocusDial.minutes(forSweepAngle: angle, previous: minutes.wrappedValue)
                }
            }
            .onEnded { _ in
                guard isTurning else { return }
                isTurning = false
                onCommit?()
            }
    }

    /// VoiceOver: swipe up/down changes the time by 1 minute.
    private struct Adjustable: ViewModifier {
        var minutes: Binding<Int>?
        var onCommit: (() -> Void)?
        func body(content: Content) -> some View {
            if let minutes {
                content
                    .accessibilityLabel("Focus time")
                    .accessibilityValue("\(minutes.wrappedValue) minutes")
                    .accessibilityAdjustableAction { direction in
                        switch direction {
                        case .increment: minutes.wrappedValue = FocusDial.clamp(minutes.wrappedValue + 1)
                        case .decrement: minutes.wrappedValue = FocusDial.clamp(minutes.wrappedValue - 1)
                        @unknown default: break
                        }
                        onCommit?()
                    }
            } else {
                content
            }
        }
    }
}

extension View {
    func focusKnob(_ minutes: Binding<Int>?, mapping: KnobControl.Mapping = .fullTurn,
                   dragThreshold: CGFloat = 0, onCommit: (() -> Void)? = nil) -> some View {
        modifier(KnobControl(minutes: minutes, mapping: mapping, dragThreshold: dragThreshold, onCommit: onCommit))
    }
}

/// A sector from 12 o'clock, clockwise (A's red disc, B's dark sector).
struct DiscSector: Shape {
    var fraction: Double
    var animatableData: Double { get { fraction } set { fraction = newValue } }

    func path(in rect: CGRect) -> Path {
        var p = Path()
        let c = CGPoint(x: rect.midX, y: rect.midY)
        guard fraction > 0 else { return p }
        p.move(to: c)
        p.addArc(center: c, radius: rect.width / 2, startAngle: .degrees(-90),
                 endAngle: .degrees(-90 + min(1, fraction) * 360), clockwise: false)
        p.closeSubpath()
        return p
    }
}

/// 60 radial ticks; every 5th is longer and thicker.
private struct Ticks: View {
    var radius: CGFloat          // outer end of the ticks
    var major: CGFloat
    var minor: CGFloat
    var color: Color = FocusPalette.ink

    var body: some View {
        ForEach(0..<60, id: \.self) { i in
            let isMajor = i % 5 == 0
            let len = isMajor ? major : minor
            Capsule().fill(color)
                .frame(width: isMajor ? 2 : 1, height: len)
                .offset(y: -(radius - len / 2))
                .rotationEffect(.degrees(Double(i) * 6))
        }
    }
}

// MARK: - A · Disc

/// Built on the A-grid (design/FOCUS_TIMER.md §7). All radii are fractions of the 362 face.
struct DiscDial: View {
    var fraction: Double
    private static let face: CGFloat = 181

    var body: some View {
        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height)
            let k = side / (2 * Self.face)
            let c = CGPoint(x: geo.size.width / 2, y: geo.size.height / 2)
            ZStack {
                Circle().fill(.white).frame(width: side, height: side)
                    .shadow(color: .black.opacity(0.06), radius: 12, y: 4)
                Ticks(radius: 173 * k, major: 12 * k, minor: 6 * k)
                ForEach(Array(stride(from: 0, to: 60, by: 5)), id: \.self) { m in
                    let a = Double(m) * 6 * .pi / 180
                    Text("\(m)").font(.system(size: 13 * k, weight: .medium)).foregroundStyle(FocusPalette.ink)
                        .position(x: c.x + 145 * k * sin(a), y: c.y - 145 * k * cos(a))
                }
                DiscSector(fraction: fraction).fill(FocusPalette.red)
                    .frame(width: 258 * k, height: 258 * k)
                    .animation(.easeOut(duration: 0.15), value: fraction)
                ZStack {
                    Circle().fill(Color(hex: "E9E4DA"))
                        .overlay(Circle().stroke(.black.opacity(0.08), lineWidth: 1))
                        .shadow(color: .black.opacity(0.18), radius: 6, y: 3)
                    Capsule().fill(FocusPalette.ink).frame(width: 3 * k, height: 22 * k).offset(y: -22 * k)
                        .rotationEffect(.degrees(fraction * 360))
                }
                .frame(width: 78 * k, height: 78 * k)
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .aspectRatio(1, contentMode: .fit)
    }
}

// MARK: - B · Square clock

/// Orange square body with a recessed face (342 / 300 in Figma). The long white hand points at the
/// minutes left, over a darker sector for the same time; a thin hand sweeps the seconds.
struct SquareClockFace: View {
    var fraction: Double
    /// Seconds hand angle as a fraction of a turn; nil hides it (set screen).
    var seconds: Double?

    var body: some View {
        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height)
            let k = side / 342
            ZStack {
                RoundedRectangle(cornerRadius: 56 * k, style: .continuous)
                    .fill(FocusFaceColor.orange)
                    .shadow(color: .black.opacity(0.18), radius: 16 * k, y: 8 * k)
                Circle().fill(FocusFaceColor.orange)
                    .overlay(Circle().stroke(FocusFaceColor.orangeDeep, lineWidth: 3 * k))
                    .shadow(color: .black.opacity(0.12), radius: 2 * k, y: -1 * k)
                    .frame(width: 300 * k, height: 300 * k)
                DiscSector(fraction: fraction).fill(.black.opacity(0.12))
                    .frame(width: 270 * k, height: 270 * k)
                    .animation(.easeOut(duration: 0.15), value: fraction)
                Ticks(radius: 140 * k, major: 11 * k, minor: 5 * k)
                Text("FOCUS").font(.system(size: 10 * k, weight: .bold)).tracking(1.5 * k)
                    .foregroundStyle(.black.opacity(0.7)).offset(y: -62 * k)
                if let seconds {
                    hand(width: 1.5 * k, length: 128 * k, color: .black, angle: seconds * 360)
                }
                hand(width: 6 * k, length: 112 * k, color: .white, angle: fraction * 360)
                Circle().fill(.white).frame(width: 18 * k, height: 18 * k)
                    .overlay(Circle().stroke(.black.opacity(0.15), lineWidth: 1))
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .aspectRatio(1, contentMode: .fit)
    }

    private func hand(width: CGFloat, length: CGFloat, color: Color, angle: Double) -> some View {
        Capsule().fill(color).frame(width: width, height: length)
            .offset(y: -length / 2)
            .rotationEffect(.degrees(angle))
    }
}

// MARK: - C · Segment display

/// Black device with a green 7-segment "MM:SS" (342 × 200 in Figma). Unlit segments stay faintly visible.
struct SegmentDevice: View {
    var text: String     // "25:00"

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                ForEach(Array(text.enumerated()), id: \.offset) { _, ch in
                    if ch == ":" { SegmentColon() } else { SegmentDigit(digit: ch.wholeNumberValue ?? 8) }
                }
            }
            .padding(.horizontal, 20)
            .frame(maxWidth: .infinity, minHeight: 130)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(FocusFaceColor.displayBlack))
            .padding([.horizontal, .top], 16)

            HStack {
                Text("FOCUS").foregroundStyle(.white.opacity(0.55))
                Spacer()
                Text("MIN").foregroundStyle(FocusFaceColor.segmentGreen)
            }
            .font(.system(size: 10, weight: .bold)).tracking(1.2)
            .padding(.horizontal, 16)
            .frame(height: 54)
        }
        .frame(maxWidth: 342)
        .background(RoundedRectangle(cornerRadius: 28, style: .continuous).fill(FocusFaceColor.deviceBlack)
            .shadow(color: .black.opacity(0.25), radius: 16, y: 8))
        .accessibilityElement()
        .accessibilityLabel(text)
    }
}

private struct SegmentDigit: View {
    var digit: Int
    // Segments a b c d e f g (top, top-right, bottom-right, bottom, bottom-left, top-left, middle).
    private static let lit: [Int: Set<Character>] = [
        0: ["a", "b", "c", "d", "e", "f"], 1: ["b", "c"], 2: ["a", "b", "g", "e", "d"], 3: ["a", "b", "g", "c", "d"],
        4: ["f", "g", "b", "c"], 5: ["a", "f", "g", "c", "d"], 6: ["a", "f", "g", "e", "c", "d"], 7: ["a", "b", "c"],
        8: ["a", "b", "c", "d", "e", "f", "g"], 9: ["a", "b", "c", "d", "f", "g"],
    ]

    var body: some View {
        let on = Self.lit[digit] ?? []
        let w: CGFloat = 52, h: CGFloat = 86, t: CGFloat = 9
        ZStack(alignment: .topLeading) {
            seg("a", on, x: t, y: 0, w: w - 2 * t, h: t)
            seg("g", on, x: t, y: (h - t) / 2, w: w - 2 * t, h: t)
            seg("d", on, x: t, y: h - t, w: w - 2 * t, h: t)
            seg("f", on, x: 0, y: t, w: t, h: (h - 3 * t) / 2)
            seg("b", on, x: w - t, y: t, w: t, h: (h - 3 * t) / 2)
            seg("e", on, x: 0, y: (h + t) / 2, w: t, h: (h - 3 * t) / 2)
            seg("c", on, x: w - t, y: (h + t) / 2, w: t, h: (h - 3 * t) / 2)
        }
        .frame(width: w, height: h, alignment: .topLeading)
    }

    private func seg(_ id: Character, _ on: Set<Character>, x: CGFloat, y: CGFloat, w: CGFloat, h: CGFloat) -> some View {
        let isOn = on.contains(id)
        return RoundedRectangle(cornerRadius: 3)
            .fill(FocusFaceColor.segmentGreen.opacity(isOn ? 1 : 0.07))
            .shadow(color: FocusFaceColor.segmentGreen.opacity(isOn ? 0.6 : 0), radius: 4)
            .frame(width: w, height: h)
            .offset(x: x, y: y)
    }
}

private struct SegmentColon: View {
    var body: some View {
        VStack(spacing: 26) {
            ForEach(0..<2, id: \.self) { _ in
                RoundedRectangle(cornerRadius: 2).fill(FocusFaceColor.segmentGreen).frame(width: 9, height: 9)
                    .shadow(color: FocusFaceColor.segmentGreen.opacity(0.6), radius: 4)
            }
        }
    }
}

/// C's big orange knob on a 270° scale: 0 at the lower left, 30 at the top, 60 at the lower right.
struct SweepKnob: View {
    var minutes: Int

    var body: some View {
        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height)
            let k = side / 240
            let c = CGPoint(x: geo.size.width / 2, y: geo.size.height / 2)
            ZStack {
                ForEach(0...60, id: \.self) { m in
                    let isMajor = m % 15 == 0
                    let len = (isMajor ? 10 : 5) * k
                    Capsule().fill(FocusPalette.ink.opacity(isMajor ? 1 : 0.45))
                        .frame(width: isMajor ? 2 : 1, height: len)
                        .offset(y: -(118 * k - len / 2))
                        .rotationEffect(.degrees(FocusDial.sweepAngle(forMinutes: m == 0 ? 1 : m) - (m == 0 ? 4.5 : 0)))
                }
                ForEach([0, 30, 60], id: \.self) { m in
                    let a = (m == 0 ? -135 : FocusDial.sweepAngle(forMinutes: m)) * .pi / 180
                    Text("\(m)").font(.system(size: 11 * k, weight: .medium)).foregroundStyle(FocusPalette.ink)
                        .position(x: c.x + 132 * k * sin(a), y: c.y - 132 * k * cos(a) + (m == 30 ? -8 : 8) * k)
                }
                Circle()
                    .fill(RadialGradient(colors: [FocusFaceColor.orange, FocusFaceColor.orangeDeep],
                                         center: .center, startRadius: 0, endRadius: 75 * k))
                    .overlay(Circle().stroke(.black.opacity(0.1), lineWidth: 1))
                    .shadow(color: .black.opacity(0.28), radius: 10 * k, y: 6 * k)
                    .frame(width: 150 * k, height: 150 * k)
                Circle().fill(.white).frame(width: 9 * k, height: 9 * k)
                    .offset(y: -58 * k)
                    .rotationEffect(.degrees(FocusDial.sweepAngle(forMinutes: minutes)))
                    .animation(.easeOut(duration: 0.12), value: minutes)
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .aspectRatio(1, contentMode: .fit)
    }
}
