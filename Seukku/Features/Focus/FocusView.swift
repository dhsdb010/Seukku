import SwiftUI
import SeukkuKit

/// Focus timer (Figma page "v0.6 Focus timer"; design/FOCUS_TIMER.md §12).
/// - Set: one way to set the time, the D ruler (the default).
/// - Running: only the time. Swipe sideways to change the look (Ruler, Disc, Clock, Segment); the choice is
///   kept for next time. Tap to show the ruler (change the time left) and End focus early; they hide again
///   after 10 s. Turn the phone on its side for a landscape view of any look.
/// - Done: the focus stamp.
struct FocusView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    @AppStorage(FocusStyle.defaultsKey, store: UserDefaults(suiteName: SharedStore.appGroupID))
    private var style: FocusStyle = .ruler
    @State private var minutes = 25
    @State private var showDone = false
    @State private var reward = FocusReward.preferred
    /// What the block that just ended earned (nil when reopened after it was already given).
    @State private var outcome: FocusReward.Outcome?

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { timeline in
            let now = timeline.date
            Group {
                if let session = model.focus, session.isRunning(at: now) {
                    FocusRunningView(session: session, now: now, style: $style)
                } else if showDone, let session = model.focus {
                    FocusDoneView(session: session, outcome: outcome) { showDone = false; dismiss() }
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
        outcome = model.claimFocusReward(now: now)
        showDone = true
    }

    // MARK: Set screen

    /// Only the default way to set the time: the D ruler, on the centre axis of the MTA grid.
    private var setScreen: some View {
        VStack(spacing: 0) {
            HStack {
                Button { dismiss() } label: {
                    Image(systemName: "xmark").font(.system(size: 18, weight: .medium)).foregroundStyle(FocusPalette.ink)
                        .frame(width: 44, height: 44, alignment: .leading).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Close")
                Spacer()
            }
            .overlay {
                Text("Focus").font(.headline).foregroundStyle(FocusPalette.ink)
                    .accessibilityAddTraits(.isHeader).allowsHitTesting(false)
            }

            Spacer(minLength: Theme.Space.s16)

            RulerFace(timeText: "\(minutes):00", bandValue: Double(minutes), minutes: $minutes,
                      hint: "Swipe the ruler under the pointer. A tick for each minute, a firmer one every 5.")

            Spacer(minLength: Theme.Space.s16)

            RewardPicker(selection: $reward)
                .padding(.bottom, Theme.Space.s12)

            Text("While it runs, swipe the screen to change how the timer looks.")
                .font(.footnote).foregroundStyle(Theme.inkMuted).multilineTextAlignment(.center)

            PrimaryButton(title: "Start focus", fill: Theme.snapBlue) {
                Task { await model.startFocus(minutes: minutes, style: style, reward: reward) }
            }
            .sensoryFeedback(.success, trigger: model.focus?.id)
            .padding(.top, Theme.Space.s16)
            .padding(.bottom, Theme.Space.s8)
        }
        .padding(.horizontal, MTA.margin)
    }
}

// MARK: - Running

/// Which way the phone is held. The app stays portrait; landscape is drawn with `Sideways`.
enum DeviceTurn: Equatable {
    case portrait, left, right   // left = top of the phone on the left (UIDeviceOrientation.landscapeLeft)

    /// Flat or unknown keeps the last value.
    func updated(with o: UIDeviceOrientation) -> DeviceTurn {
        switch o {
        case .portrait, .portraitUpsideDown: .portrait
        case .landscapeLeft: .left
        case .landscapeRight: .right
        default: self
        }
    }
}

struct FocusRunningView: View {
    @Environment(AppModel.self) private var model
    var session: FocusSession
    var now: Date
    @Binding var style: FocusStyle

    /// Swipe order; the ruler (the default) comes first.
    static let pages: [FocusStyle] = [.ruler, .disc, .square, .segment]
    static let hideAfter: Duration = .seconds(10)

    @State private var showsControls = false
    @State private var hideToken = UUID()
    @State private var endArmed = false
    /// Minutes under the finger while the ruler is being swiped; nil when it's just running.
    @State private var turning: Int?
    @State private var turn = DeviceTurn.portrait
    @AppStorage(SegmentLook.colorKey, store: UserDefaults(suiteName: SharedStore.appGroupID)) private var segmentColor = 0
    @AppStorage(SegmentLook.brightnessKey, store: UserDefaults(suiteName: SharedStore.appGroupID)) private var segmentBrightness = 1.0

    private var landscape: Bool { turn != .portrait }
    private var dark: Bool { style == .segment }
    /// What the faces show: the new time while the ruler is being swiped, otherwise the time left.
    private var shown: TimeInterval { turning.map { TimeInterval($0 * 60) } ?? session.remaining(at: now) }

    private var timeLeft: Binding<Int> {
        // A planned block can't be cut below the plan's time; the ruler stops there.
        Binding(get: { turning ?? session.remainingMinutes(at: now) },
                set: { turning = max($0, session.minimumRemainingMinutes(at: now)) })
    }

    var body: some View {
        ZStack {
            (dark ? Color.black : FocusPalette.face).ignoresSafeArea()
            Sideways(enabled: landscape, angle: turn == .right ? -90 : 90) { content }
        }
        .statusBarHidden(landscape || dark)
        .persistentSystemOverlays(landscape ? .hidden : .automatic)
        .toolbar(.hidden, for: .navigationBar)
        .animation(.easeInOut(duration: 0.25), value: landscape)
        .onAppear {
            UIApplication.shared.isIdleTimerDisabled = true
            UIDevice.current.beginGeneratingDeviceOrientationNotifications()
            turn = turn.updated(with: UIDevice.current.orientation)
        }
        .onDisappear {
            UIApplication.shared.isIdleTimerDisabled = false
            UIDevice.current.endGeneratingDeviceOrientationNotifications()
        }
        .onReceive(NotificationCenter.default.publisher(for: UIDevice.orientationDidChangeNotification)) { _ in
            turn = turn.updated(with: UIDevice.current.orientation)
        }
    }

    private var content: some View {
        ZStack {
            TabView(selection: $style) {
                ForEach(Self.pages, id: \.self) { s in
                    face(s)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .contentShape(Rectangle())
                        .tag(s)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .onTapGesture { setControls(!showsControls) }
            .sensoryFeedback(.selection, trigger: style)
            .accessibilityHint("Swipe left or right to change how the timer looks. Double-tap to show controls.")

            if showsControls { controls.transition(.move(edge: .bottom).combined(with: .opacity)) }
        }
    }

    // MARK: Faces (display only; the time changes with the ruler in the controls)

    @ViewBuilder private func face(_ s: FocusStyle) -> some View {
        switch s {
        case .ruler:
            VStack(spacing: Theme.Space.s4) {
                Text(FocusSession.clockText(shown))
                    .font(.focusNumber(landscape ? 200 : 120)).tracking(landscape ? -2 : -1.2).monospacedDigit()
                    .foregroundStyle(FocusFaceColor.orange)
                    .lineLimit(1).minimumScaleFactor(0.5)
                    .contentTransition(.numericText())
                Text("MIN : SEC").swissLabel()
            }
            .padding(.horizontal, landscape ? 72 : MTA.margin)
            .accessibilityElement(children: .combine)
        case .disc:
            DiscDial(fraction: shown / 3600)
                .padding(landscape ? 24 : 20)
                .accessibilityLabel("\(FocusSession.clockText(shown)) left")
        case .square:
            // The seconds hand counts the seconds that have passed, so it turns clockwise like a real clock,
            // and it steps a whole second at a time so it always lands on a tick.
            let secs = turning == nil ? FocusDial.secondsHandFraction(remaining: session.remaining(at: now)) : nil
            SquareClockFace(fraction: shown / 3600, seconds: secs)
                .padding(landscape ? 24 : 30)
                .accessibilityLabel("\(FocusSession.clockText(shown)) left")
        case .segment:
            let clock = SegmentClock.text(seconds: shown)
            if landscape {
                SegmentLandscapeView(session: session, now: now, color: SegmentLook.color(segmentColor),
                                     brightness: segmentBrightness, override: turning.map { TimeInterval($0 * 60) })
            } else {
                SegmentDevice(text: clock.text, unit: clock.unit == .minSec ? "MIN" : "HR",
                              color: SegmentLook.color(segmentColor), brightness: segmentBrightness)
                    .padding(.horizontal, MTA.margin)
            }
        }
    }

    // MARK: Controls (tap to show; hide again after 10 s)

    private var controls: some View {
        VStack(spacing: Theme.Space.s12) {
            // The sticker developing sits at the top, clear of the face; the time controls stay at the bottom.
            RewardProgress(session: session, now: now, onDark: dark)
                .padding(.top, landscape ? 16 : 8)
            Spacer()
            HStack(spacing: 6) {
                ForEach(Self.pages, id: \.self) { s in
                    Circle().fill(dark ? Color.white : FocusPalette.ink)
                        .opacity(s == style ? 1 : 0.25)
                        .frame(width: 6, height: 6)
                }
            }
            .accessibilityHidden(true)
            RulerBand(value: turning.map(Double.init) ?? session.remaining(at: now) / 60)
                .rulerControl(timeLeft, dragThreshold: 6, onCommit: commit)
                .frame(maxWidth: 342)
            Text("\(FocusSession.clockText(session.remaining(at: now))) left · ends \(session.endDate.formatted(date: .omitted, time: .shortened))")
                .font(.footnote.weight(.medium)).monospacedDigit()
                .foregroundStyle(dark ? Color.white.opacity(0.6) : Theme.inkMuted)
            GhostButton(title: endArmed ? "Tap again to end" : "End focus early", onDark: dark) {
                if endArmed {
                    Task { await model.endFocusEarly() }
                } else {
                    endArmed = true
                    scheduleHide()
                }
            }
            .frame(maxWidth: 342)
            .sensoryFeedback(.warning, trigger: endArmed) { _, armed in armed }
        }
        .padding(.horizontal, landscape ? 72 : MTA.margin)
        .padding(.bottom, Theme.Space.s8)
        .frame(maxWidth: .infinity)
        .background(alignment: .bottom) {
            LinearGradient(colors: [(dark ? Color.black : FocusPalette.face).opacity(0), dark ? .black : FocusPalette.face],
                           startPoint: .top, endPoint: UnitPoint(x: 0.5, y: 0.35))
                .frame(height: 260)
                .allowsHitTesting(false)
        }
    }

    private func setControls(_ visible: Bool) {
        withAnimation(.easeOut(duration: 0.25)) { showsControls = visible }
        if visible { scheduleHide() } else { endArmed = false }
    }

    /// Hides the controls 10 s after the last touch on them, so the screen goes back to just the time.
    private func scheduleHide() {
        let token = UUID()
        hideToken = token
        Task {
            try? await Task.sleep(for: Self.hideAfter)
            guard hideToken == token, turning == nil else { return }
            setControls(false)
        }
    }

    private func commit() {
        guard let minutes = turning else { scheduleHide(); return }
        Task {
            await model.setFocusRemaining(minutes: minutes)
            turning = nil
            scheduleHide()
        }
    }
}

// MARK: - Done

/// The result: the finished holo sticker, the sticker as far as it developed, or just the time (no guilt copy, N0).
struct FocusDoneView: View {
    var session: FocusSession
    var outcome: FocusReward.Outcome?
    var onDone: () -> Void

    var body: some View {
        let reward = session.reward ?? .default
        VStack(spacing: 0) {
            Spacer()
            switch outcome {
            case .full(let r):
                DevelopingSticker(r.shape, tint: Theme.tint(r.tint), developed: 1, holo: true)
                    .frame(width: 180, height: 180)
                    .rotationEffect(.degrees(-6))
                    .accessibilityLabel("\(r.name) sticker with a holo rim")
                Text("\(session.minutes) min").font(.focusNumber(48)).tracking(-0.48)
                    .foregroundStyle(FocusPalette.ink).padding(.top, Theme.Space.s24)
                Text("Focus done. Your \(r.name.lowercased()) sticker developed, holo rim and all. It's in your Sticker Book.")
                    .font(.body).foregroundStyle(Theme.inkMuted).multilineTextAlignment(.center)
                    .padding(.top, Theme.Space.s8)
            case .unfinished(let r, let developed):
                DevelopingSticker(r.shape, tint: Theme.tint(r.tint), developed: developed)
                    .frame(width: 160, height: 160)
                    .accessibilityLabel("\(r.name) sticker, \(Int(developed * 100)) percent developed")
                Text(stoppedText).font(.swissTitle).foregroundStyle(FocusPalette.ink).padding(.top, Theme.Space.s24)
                Text("Your \(r.name.lowercased()) sticker stopped at \(Int(developed * 100))%. It's in your Sticker Book just as it is.")
                    .font(.body).foregroundStyle(Theme.inkMuted).multilineTextAlignment(.center)
                    .padding(.top, Theme.Space.s8)
            case .nothing(let reason):
                DevelopingSticker(reward.shape, tint: Theme.tint(reward.tint),
                                  developed: FocusReward.developed(session, at: session.endedEarlyAt ?? session.endDate))
                    .frame(width: 120, height: 120).opacity(0.6)
                    .accessibilityHidden(true)
                Text(session.endedEarlyAt == nil ? "\(session.minutes) min" : stoppedText)
                    .font(.swissTitle).foregroundStyle(FocusPalette.ink).padding(.top, Theme.Space.s24)
                Text(reason.isEmpty ? "Nice start." : reason)
                    .font(.body).foregroundStyle(Theme.inkMuted).multilineTextAlignment(.center)
                    .padding(.top, Theme.Space.s8)
            case nil:
                Text(session.endedEarlyAt == nil ? "\(session.minutes) min" : stoppedText)
                    .font(.swissTitle).foregroundStyle(FocusPalette.ink)
                Text("Focus done.").font(.body).foregroundStyle(Theme.inkMuted).padding(.top, 4)
            }
            Spacer()
            PrimaryButton(title: "Done", action: onDone).padding(.bottom, Theme.Space.s8)
        }
        .padding(.horizontal, Grid.margin)
        .sensoryFeedback(.success, trigger: session.isRewarded)
    }

    private var stoppedText: String {
        "Stopped at \(max(0, Int((session.endedEarlyAt ?? .now).timeIntervalSince(session.startDate) / 60))) min."
    }
}
