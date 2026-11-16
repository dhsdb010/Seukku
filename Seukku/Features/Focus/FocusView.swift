import SwiftUI
import SeukkuKit

/// Focus timer, sample A "Disc" (Figma page "v0.6 Focus timer").
/// Set screen → timer-only screen while it runs → done screen with the focus stamp.
/// App blocking (Screen Time) is Phase 2 and not shown here.
struct FocusView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    @State private var minutes = 25
    @State private var showDone = false

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { timeline in
            let now = timeline.date
            Group {
                if let session = model.focus, session.isRunning(at: now) {
                    FocusRunningView(session: session, now: now)
                } else if showDone, let session = model.focus {
                    FocusDoneView(session: session) { showDone = false; dismiss() }
                } else {
                    setScreen
                }
            }
            .onChange(of: model.focus?.isRunning(at: now) ?? false) { wasRunning, isRunning in
                // The block just ended (by time or early): show the result and hand out the stamp.
                if wasRunning && !isRunning { finish(now: now) }
            }
        }
        .background(FocusPalette.face.ignoresSafeArea())
        .onAppear {
            model.refreshFocus()
            // Opened from the "Focus done" alert or after a widget-started block: show the result once.
            if let s = model.focus, s.isComplete(), !s.isRewarded { finish(now: .now) }
        }
    }

    private func finish(now: Date) {
        model.refreshFocus()
        model.claimFocusStamp(now: now)
        showDone = true
    }

    // MARK: Set screen

    private var setScreen: some View {
        VStack(alignment: .leading, spacing: 0) {
            GridNavBar(title: "Focus") {
                NavIconButton(systemImage: "xmark", label: "Close") { dismiss() }
            }

            DiscDial(fraction: Double(minutes) / 60, minutes: $minutes)
                .padding(.horizontal, 20 - Grid.margin)
                .frame(maxWidth: .infinity)
                .padding(.top, Theme.Space.s16)

            HStack(alignment: .lastTextBaseline) {
                VStack(alignment: .leading, spacing: 0) {
                    Text("\(minutes)").font(.focusNumber(88)).tracking(-0.88).monospacedDigit()
                        .foregroundStyle(FocusPalette.ink)
                        .contentTransition(.numericText())
                    Text("MIN").swissLabel()
                }
                Spacer(minLength: Theme.Space.s16)
                Text("Turn the knob. One tick per minute, a firmer one every 5.")
                    .font(.footnote).foregroundStyle(Theme.inkMuted)
                    .frame(maxWidth: 170, alignment: .leading)
            }
            .padding(.top, Theme.Space.s16)

            HStack(spacing: Grid.gutter) {
                ForEach(FocusDial.presets, id: \.self) { preset in
                    ChipView(title: "\(preset)", isSelected: preset == minutes) { minutes = preset }
                        .frame(maxWidth: .infinity)
                }
            }
            .padding(.top, Theme.Space.s8)

            Spacer(minLength: Theme.Space.s16)

            PrimaryButton(title: "Start focus", fill: Theme.snapBlue) {
                Task { await model.startFocus(minutes: minutes) }
            }
            .sensoryFeedback(.success, trigger: model.focus?.id)
            .padding(.bottom, Theme.Space.s8)
        }
        .padding(.horizontal, Grid.margin)
    }
}

// MARK: - Timer only (running)

/// Only the timer, centred (Figma "A · Timer only"). Tap once to show "End focus early".
struct FocusRunningView: View {
    @Environment(AppModel.self) private var model
    var session: FocusSession
    var now: Date

    @State private var showsControls = false
    @State private var confirmEnd = false
    /// Minutes under the finger while the knob is being turned; nil when it's just running.
    @State private var turning: Int?

    /// The knob reads the minutes left; turning it sets a new time left (it doesn't restart the block).
    private var knob: Binding<Int> {
        Binding(get: { turning ?? session.remainingMinutes(at: now) }, set: { turning = $0 })
    }

    var body: some View {
        ZStack {
            FocusPalette.face.ignoresSafeArea()
            DiscDial(fraction: turning.map { Double($0) / 60 } ?? session.dialFraction(at: now),
                     minutes: knob, dragThreshold: 6) {
                guard let minutes = turning else { return }
                Task {
                    await model.setFocusRemaining(minutes: minutes)
                    turning = nil
                }
            }
            .padding(.horizontal, 20)

            if showsControls {
                VStack(spacing: Theme.Space.s8) {
                    Spacer()
                    Text("\(FocusSession.clockText(session.remaining(at: now))) left · ends \(session.endDate.formatted(date: .omitted, time: .shortened))")
                        .font(.footnote.weight(.medium)).monospacedDigit().foregroundStyle(Theme.inkMuted)
                    GhostButton(title: "End focus early") { confirmEnd = true }
                }
                .padding(.horizontal, Grid.margin)
                .padding(.bottom, Theme.Space.s8)
                .transition(.opacity)
            }
        }
        .contentShape(Rectangle())
        .onTapGesture { withAnimation(.easeOut(duration: 0.2)) { showsControls.toggle() } }
        .toolbar(.hidden, for: .navigationBar)
        .statusBarHidden(false)
        .onAppear { UIApplication.shared.isIdleTimerDisabled = true }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
        .confirmationDialog("End this focus now?", isPresented: $confirmEnd, titleVisibility: .visible) {
            Button("End focus", role: .destructive) { Task { await model.endFocusEarly() } }
            Button("Keep going", role: .cancel) {}
        }
    }
}

// MARK: - Done

struct FocusDoneView: View {
    var session: FocusSession
    var onDone: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            Spacer()
            if let stopped = session.endedEarlyAt {
                // Ending early carries no guilt copy (rulebook N0).
                Text("Stopped at \(max(0, Int(stopped.timeIntervalSince(session.startDate) / 60))) min.")
                    .font(.swissTitle).foregroundStyle(FocusPalette.ink)
                Text("Nice start.").font(.body).foregroundStyle(Theme.inkMuted).padding(.top, 4)
            } else {
                StickerView(.star, tint: FocusPalette.red)
                    .frame(width: 160, height: 160)
                    .rotationEffect(.degrees(-6))
                    .accessibilityLabel("Focus stamp")
                Text("\(session.minutes) min").font(.focusNumber(48)).tracking(-0.48)
                    .foregroundStyle(FocusPalette.ink).padding(.top, Theme.Space.s24)
                Text("Focus done. A focus stamp is in your Sticker Book.")
                    .font(.body).foregroundStyle(Theme.inkMuted).multilineTextAlignment(.center)
                    .padding(.top, Theme.Space.s8)
            }
            Spacer()
            PrimaryButton(title: "Done", action: onDone).padding(.bottom, Theme.Space.s8)
        }
        .padding(.horizontal, Grid.margin)
        .sensoryFeedback(.success, trigger: session.isRewarded)
    }
}

// MARK: - Disc dial (sample A)

/// The disc dial, built on the A-grid (design/FOCUS_TIMER.md §7). All radii are fractions of the 362 face.
/// Pass a `minutes` binding to make it a knob; pass nil for the running, read-only face.
struct DiscDial: View {
    var fraction: Double
    var minutes: Binding<Int>?
    /// 0 on the set screen (a touch sets the time). The running screen needs a real turn, so a tap
    /// can't change the time by accident; taps there show the controls instead.
    var dragThreshold: CGFloat = 0
    /// Called when the finger lifts (and after a VoiceOver adjust), so the caller can save the new time.
    var onCommit: (() -> Void)? = nil

    @State private var isTurning = false

    private static let face: CGFloat = 181

    var body: some View {
        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height)
            let k = side / (2 * Self.face)
            let c = CGPoint(x: geo.size.width / 2, y: geo.size.height / 2)
            ZStack {
                Circle().fill(.white).frame(width: side, height: side)
                    .shadow(color: .black.opacity(0.06), radius: 12, y: 4)

                ForEach(0..<60, id: \.self) { i in
                    let major = i % 5 == 0
                    Capsule()
                        .fill(FocusPalette.ink)
                        .frame(width: major ? 2 : 1, height: (major ? 12 : 6) * k)
                        .offset(y: -(major ? 167 : 170) * k)
                        .rotationEffect(.degrees(Double(i) * 6))
                }

                ForEach(Array(stride(from: 0, to: 60, by: 5)), id: \.self) { m in
                    let a = Double(m) * 6 * .pi / 180
                    Text("\(m)").font(.system(size: 13 * k, weight: .medium)).foregroundStyle(FocusPalette.ink)
                        .position(x: c.x + 145 * k * sin(a), y: c.y - 145 * k * cos(a))
                }

                DiscSector(fraction: fraction).fill(FocusPalette.red)
                    .frame(width: 258 * k, height: 258 * k)
                    .animation(.easeOut(duration: 0.15), value: fraction)

                knob(k: k)
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .contentShape(Circle())
            .gesture(dragGesture(center: c))
        }
        .aspectRatio(1, contentMode: .fit)
        .modifier(KnobHaptics(minutes: minutes?.wrappedValue ?? 0, isActive: isTurning || dragThreshold == 0))
        .accessibilityElement(children: .ignore)
        .modifier(AdjustableIfKnob(minutes: minutes, onCommit: onCommit))
    }

    private func knob(k: CGFloat) -> some View {
        ZStack {
            Circle().fill(Color(hex: "E9E4DA"))
                .overlay(Circle().stroke(.black.opacity(0.08), lineWidth: 1))
                .shadow(color: .black.opacity(0.18), radius: 6, y: 3)
            Capsule().fill(FocusPalette.ink).frame(width: 3 * k, height: 22 * k).offset(y: -22 * k)
                .rotationEffect(.degrees(fraction * 360))
        }
        .frame(width: 78 * k, height: 78 * k)
    }

    private func dragGesture(center: CGPoint) -> some Gesture {
        DragGesture(minimumDistance: dragThreshold)
            .onChanged { value in
                guard let minutes else { return }
                let dx = value.location.x - center.x, dy = value.location.y - center.y
                guard dx * dx + dy * dy > 16 * 16 else { return }   // the very centre has no stable angle
                isTurning = true
                let angle = FocusDial.angle(dx: dx, dy: dy)
                minutes.wrappedValue = FocusDial.minutes(forAngle: angle, previous: minutes.wrappedValue)
            }
            .onEnded { _ in
                guard isTurning else { return }
                isTurning = false
                onCommit?()
            }
    }
}

/// The red disc: a sector from 12 o'clock, clockwise.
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

/// Rulebook §11.1: a tick each minute, firmer every 5, a rigid stop at the ends.
private struct KnobHaptics: ViewModifier {
    var minutes: Int
    /// Off while the timer just runs down by itself: haptics only answer the user's hand.
    var isActive: Bool
    func body(content: Content) -> some View {
        content.sensoryFeedback(trigger: minutes) { old, new -> SensoryFeedback? in
            guard isActive else { return nil }
            switch FocusDial.tick(from: old, to: new) {
            case .none: return nil
            case .minute: return .selection
            case .fiveMinute: return .impact(weight: .medium)
            case .endStop: return .impact(flexibility: .rigid, intensity: 1)
            }
        }
    }
}

/// VoiceOver: swipe up/down changes the time by 1 minute.
private struct AdjustableIfKnob: ViewModifier {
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
