import SwiftUI
import SeukkuKit

/// Focus timer (Figma page "v0.6 Focus timer"): pick a face (A disc, B square clock, C segment, D ruler),
/// set the time, then a timer-only screen while it runs, then the done screen with the focus stamp.
/// App blocking (Screen Time) is Phase 2 and not shown here.
struct FocusView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    @AppStorage(FocusStyle.defaultsKey, store: UserDefaults(suiteName: SharedStore.appGroupID))
    private var style: FocusStyle = .disc
    @State private var minutes = 25
    @State private var showDone = false
    @AppStorage(SegmentLook.colorKey, store: UserDefaults(suiteName: SharedStore.appGroupID)) private var segmentColor = 0
    @AppStorage(SegmentLook.brightnessKey, store: UserDefaults(suiteName: SharedStore.appGroupID)) private var segmentBrightness = 1.0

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

    /// On the MTA grid (4 columns, 30 margins, 15 gutters): the close glyph and chips start on the margin,
    /// the face sits centred between the chips and the readout, the readout puts the number in columns 1–2
    /// and the hint in columns 3–4, and the four presets take one column each.
    private var setScreen: some View {
        VStack(alignment: .leading, spacing: 0) {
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

            HStack(spacing: Theme.Space.s8) {
                ForEach(FocusStyle.allCases, id: \.self) { s in
                    ChipView(title: s.displayName, isSelected: s == style) { style = s }
                }
            }
            .padding(.top, Theme.Space.s8)

            face
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(.vertical, Theme.Space.s16)

            // C2's panels set the time (and colour, brightness); the other faces use the readout and presets.
            if style != .segment {
                readout

                HStack(spacing: MTA.gutter) {
                    ForEach(FocusDial.presets, id: \.self) { preset in
                        ChipView(title: "\(preset)", isSelected: preset == minutes, fills: true) { minutes = preset }
                            .containerRelativeFrame(.horizontal) { w, _ in MTA.span(1, in: w) }
                    }
                }
                .padding(.top, Theme.Space.s16)
            }

            PrimaryButton(title: "Start focus", fill: Theme.snapBlue) {
                Task { await model.startFocus(minutes: minutes, style: style) }
            }
            .sensoryFeedback(.success, trigger: model.focus?.id)
            .padding(.top, Theme.Space.s24)
            .padding(.bottom, Theme.Space.s8)
        }
        .padding(.horizontal, MTA.margin)
    }

    @ViewBuilder private var face: some View {
        switch style {
        case .disc:
            DiscDial(fraction: Double(minutes) / 60)
                .focusKnob($minutes)
                .padding(.horizontal, 20 - MTA.margin)   // the 362 face (Figma A) is wider than the margins
        case .square:
            SquareClockFace(fraction: Double(minutes) / 60, seconds: nil)
                .focusKnob($minutes)
                .frame(maxWidth: 342)
        case .segment:
            let clock = SegmentClock.text(minutes: minutes)
            VStack(spacing: Theme.Space.s12) {
                SegmentDevice(text: clock.text, unit: clock.unit == .minSec ? "MIN" : "HR",
                              color: SegmentLook.color(segmentColor), brightness: segmentBrightness)
                SegmentControlPanels(minutes: $minutes, colorIndex: $segmentColor, brightness: $segmentBrightness)
            }
        case .ruler:
            RulerFace(timeText: "\(minutes):00", bandValue: Double(minutes), minutes: $minutes,
                      hint: "Swipe the ruler under the pointer. A tick for each minute, a firmer one every 5.")
        }
    }

    /// The number and hint under the face. C's display already shows the time, so it only gets the hint.
    @ViewBuilder private var readout: some View {
        switch style {
        case .disc:
            // Number in columns 1–2, hint in columns 3–4, centred on each other.
            HStack(alignment: .center, spacing: MTA.gutter) {
                VStack(alignment: .leading, spacing: 0) {
                    Text("\(minutes)").font(.focusNumber(88)).tracking(-0.88).monospacedDigit()
                        .foregroundStyle(FocusPalette.ink).contentTransition(.numericText())
                    Text("MIN").swissLabel()
                }
                .containerRelativeFrame(.horizontal, alignment: .leading) { w, _ in MTA.span(2, in: w) }
                hint("Turn the knob. One tick per minute, a firmer one every 5.")
                    .fixedSize(horizontal: false, vertical: true)
                    .containerRelativeFrame(.horizontal, alignment: .leading) { w, _ in MTA.span(2, in: w) }
            }
        case .square:
            // "25:00" is wider than two columns, so the hint goes under it, on the same left edge.
            VStack(alignment: .leading, spacing: Theme.Space.s4) {
                Text(String(format: "%d:00", minutes)).font(.focusNumber(88)).tracking(-0.88).monospacedDigit()
                    .foregroundStyle(FocusPalette.ink).contentTransition(.numericText())
                hint("Long hand = minutes left. Turn it around the face, with a tick each minute.")
                    .fixedSize(horizontal: false, vertical: true)
            }
        case .segment, .ruler:
            EmptyView()   // the display / the ruler face already shows the time
        }
    }

    private func hint(_ text: String) -> some View {
        Text(text).font(.footnote).foregroundStyle(Theme.inkMuted)
    }
}

// MARK: - Timer only (running)

/// Only the timer, centred (Figma "A/B · Timer only"); turning the face sets a new time left.
/// Segment turns the phone sideways and fills the screen (Figma "C · Segment — StandBy"), with no knob.
/// A tap shows "End focus early".
struct FocusRunningView: View {
    @Environment(AppModel.self) private var model
    var session: FocusSession
    var now: Date

    @State private var showsControls = false
    @State private var confirmEnd = false
    /// Minutes under the finger while the knob is being turned; nil when it's just running.
    @State private var turning: Int?
    @AppStorage(SegmentLook.colorKey, store: UserDefaults(suiteName: SharedStore.appGroupID)) private var segmentColor = 0
    @AppStorage(SegmentLook.brightnessKey, store: UserDefaults(suiteName: SharedStore.appGroupID)) private var segmentBrightness = 1.0

    private var isSegment: Bool { session.style == .segment }
    /// Segment is drawn sideways, so it confirms with a second tap on the same button instead of a
    /// (portrait) system dialog.
    @State private var endArmed = false

    /// The knob reads the minutes left; turning it sets a new time left (it doesn't restart the block).
    private var knob: Binding<Int> {
        Binding(get: { turning ?? session.remainingMinutes(at: now) }, set: { turning = $0 })
    }

    private var fraction: Double { turning.map { Double($0) / 60 } ?? session.dialFraction(at: now) }

    private func commit() {
        guard let minutes = turning else { return }
        Task {
            await model.setFocusRemaining(minutes: minutes)
            turning = nil
        }
    }

    var body: some View {
        ZStack {
            (isSegment ? Color.black : FocusPalette.face).ignoresSafeArea()
            Sideways(enabled: isSegment) { runningContent }
        }
        .statusBarHidden(isSegment)
        .persistentSystemOverlays(isSegment ? .hidden : .automatic)
        .contentShape(Rectangle())
        .onTapGesture { withAnimation(.easeOut(duration: 0.2)) { showsControls.toggle() } }
        .toolbar(.hidden, for: .navigationBar)
        .onAppear { UIApplication.shared.isIdleTimerDisabled = true }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
        .confirmationDialog("End this focus now?", isPresented: $confirmEnd, titleVisibility: .visible) {
            Button("End focus", role: .destructive) { Task { await model.endFocusEarly() } }
            Button("Keep going", role: .cancel) {}
        }
    }

    /// The face plus the tap-to-show controls. For Segment the whole thing is drawn sideways.
    private var runningContent: some View {
        ZStack {
            runningFace
            if showsControls {
                VStack(spacing: Theme.Space.s8) {
                    Spacer()
                    Text("\(FocusSession.clockText(session.remaining(at: now))) left · ends \(session.endDate.formatted(date: .omitted, time: .shortened))")
                        .font(.footnote.weight(.medium)).monospacedDigit()
                        .foregroundStyle(isSegment ? Color.white.opacity(0.6) : Theme.inkMuted)
                    GhostButton(title: endArmed ? "Tap again to end" : "End focus early", onDark: isSegment) {
                        guard isSegment else { confirmEnd = true; return }
                        if endArmed {
                            Task { await model.endFocusEarly() }
                        } else {
                            endArmed = true
                            Task { try? await Task.sleep(for: .seconds(5)); endArmed = false }
                        }
                    }
                    .sensoryFeedback(.warning, trigger: endArmed) { _, armed in armed }
                        .frame(maxWidth: isSegment ? 320 : .infinity)
                }
                .padding(.horizontal, isSegment ? 72 : Grid.margin)
                .padding(.bottom, isSegment ? 20 : Theme.Space.s8)
                .frame(maxWidth: .infinity)
                .background(alignment: .bottom) {
                    if isSegment { LinearGradient(colors: [.clear, .black.opacity(0.85)], startPoint: .top, endPoint: .bottom).frame(height: 160) }
                }
                .transition(.opacity)
            }
        }
    }

    @ViewBuilder private var runningFace: some View {
        switch session.style {
        case .disc:
            DiscDial(fraction: fraction)
                .focusKnob(knob, dragThreshold: 6, onCommit: commit)
                .padding(.horizontal, 20)
        case .square:
            let secs = session.remaining(at: now).truncatingRemainder(dividingBy: 60) / 60
            SquareClockFace(fraction: fraction, seconds: turning == nil ? secs : nil)
                .focusKnob(knob, dragThreshold: 6, onCommit: commit)
                .padding(.horizontal, 30)
        case .segment:
            // No knob while it runs: the whole (landscape) screen is the display. Tap for "End focus early".
            SegmentLandscapeView(session: session, now: now, color: SegmentLook.color(segmentColor), brightness: segmentBrightness)
        case .ruler:
            // The band glides as time runs down; a real swipe sets a new time left.
            RulerFace(timeText: turning.map { "\($0):00" } ?? FocusSession.clockText(session.remaining(at: now)),
                      bandValue: turning.map(Double.init) ?? session.remaining(at: now) / 60,
                      minutes: knob, dragThreshold: 6, onCommit: commit)
                .padding(.horizontal, MTA.margin)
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
