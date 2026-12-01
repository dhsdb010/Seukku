import SwiftUI
import SeukkuKit

// Live Activity views (Figma "v0.9 · Live Activities"): a black MTA card, bold system numbers, one red.
// Shared by the widget extension and the in-app Lock Screen preview. Everything that moves while a block
// runs is a `timerInterval` view, which iOS animates on its own, so nothing is pushed to the activity.

enum LAPalette {
    static let red = Color(hex: "FF0000")
    static let yellow = Color(hex: "FFD51F")
    static let muted = Color.white.opacity(0.6)
    static let track = Color.white.opacity(0.18)
}

/// Small caps label, like `.mtaLabel()` in the app.
struct LALabel: View {
    var text: String
    var color: Color = LAPalette.muted

    var body: some View {
        Text(text.uppercased())
            .font(.system(size: 11, weight: .bold)).tracking(0.66)
            .foregroundStyle(color)
            .lineLimit(1)
    }
}

/// The focus ruler, compact: a tick every 5 minutes (taller every 15) over a red bar.
/// With `range` the bar fills by itself as time passes; otherwise it shows `fraction`.
struct LARuler: View {
    var minutes: Int
    var range: ClosedRange<Date>?
    var fraction: Double = 0

    private var step: Int { minutes > 60 ? 10 : 5 }

    var body: some View {
        VStack(spacing: 2) {
            GeometryReader { g in
                let ticks = Array(stride(from: 0, through: minutes, by: step))
                ForEach(ticks, id: \.self) { m in
                    let major = m % 15 == 0 || m == minutes
                    let h: CGFloat = major ? 10 : 6
                    Rectangle().fill(.white.opacity(0.4))
                        .frame(width: 1.5, height: h)
                        .position(x: min(g.size.width - 0.75, max(0.75, g.size.width * CGFloat(m) / CGFloat(max(minutes, 1)))),
                                  y: 10 - h / 2)
                }
            }
            .frame(height: 10)
            bar
        }
        .accessibilityHidden(true)
    }

    @ViewBuilder private var bar: some View {
        if let range {
            ProgressView(timerInterval: range, countsDown: false) { EmptyView() } currentValueLabel: { EmptyView() }
                .progressViewStyle(.linear)
                .tint(LAPalette.red)
        } else {
            Capsule().fill(LAPalette.track).frame(height: 4)
                .overlay(alignment: .leading) {
                    GeometryReader { g in Capsule().fill(LAPalette.red).frame(width: g.size.width * min(1, max(0, fraction))) }
                }
        }
    }
}

/// The reward sticker inside a red ring that fills as the block runs. Done adds the holo foil rim (H4).
struct LARewardRing: View {
    var reward: FocusReward
    var range: ClosedRange<Date>?
    var fraction: Double = 0
    var holo = false
    var size: CGFloat = 60

    var body: some View {
        ZStack {
            if let range {
                ProgressView(timerInterval: range, countsDown: false) { EmptyView() } currentValueLabel: { EmptyView() }
                    .progressViewStyle(.circular)
                    .tint(LAPalette.red)
            } else {
                Circle().stroke(LAPalette.track, lineWidth: 4)
                Circle().trim(from: 0, to: min(1, max(0, fraction)))
                    .stroke(LAPalette.red, style: StrokeStyle(lineWidth: 4))
                    .rotationEffect(.degrees(-90))
            }
            StickerView(reward.shape, tint: reward.tintOnBlack, outline: 7)
                .overlay {
                    if holo {
                        StickerShape(reward.shape)
                            .stroke(AngularGradient(colors: [.pink, .cyan, .green, .yellow, .pink], center: .center), lineWidth: 2.5)
                            .padding(size * 0.03)
                    }
                }
                .padding(size * 0.2)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// Sticker-style burst with a number in it (the countdown's sticker).
struct BurstShape: Shape {
    var points = 14
    var inner: CGFloat = 0.8

    func path(in rect: CGRect) -> Path {
        let c = CGPoint(x: rect.midX, y: rect.midY), r = min(rect.width, rect.height) / 2
        var p = Path()
        for i in 0..<(points * 2) {
            let a = Double(i) * .pi / Double(points) - .pi / 2
            let rr = i.isMultiple(of: 2) ? r : r * inner
            let pt = CGPoint(x: c.x + rr * cos(a), y: c.y + rr * sin(a))
            if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
        }
        p.closeSubpath()
        return p
    }
}

struct BurstSticker: View {
    var text: String
    var size: CGFloat = 60

    var body: some View {
        ZStack {
            BurstShape().fill(.white).padding(-size * 0.05)
            BurstShape().fill(LAPalette.yellow)
            Text(text).font(.system(size: size * 0.3, weight: .black)).foregroundStyle(.black)
                .minimumScaleFactor(0.5).lineLimit(1).padding(size * 0.18)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

// MARK: - Focus

/// What the focus activity is showing.
enum FocusPhase {
    case running, stopped, done

    init(_ state: FocusActivityAttributes.ContentState, isStale: Bool) {
        if state.endedEarly { self = .stopped }
        else if state.finished || isStale { self = .done }
        else { self = .running }
    }
}

extension FocusReward {
    /// The sticker's colour, or its shape's default when it would vanish on the black card.
    var tintOnBlack: Color {
        let hex = tint.hasPrefix("#") ? String(tint.dropFirst()) : tint
        guard hex.count == 6, let v = Int(hex, radix: 16) else { return StickerView.defaultTint(shape) }
        let r = Double((v >> 16) & 0xFF), g = Double((v >> 8) & 0xFF), b = Double(v & 0xFF)
        let luminance = (0.299 * r + 0.587 * g + 0.114 * b) / 255
        return luminance < 0.25 ? StickerView.defaultTint(shape) : Color(hex: hex)
    }
}

extension FocusActivityAttributes {
    var shownReward: FocusReward { reward ?? .default }
    /// Right-hand label: the pack sticker for a planned block, otherwise the sticker's name.
    var sideLabel: String { badge ?? shownReward.name }
}

/// "25 min", "1 h", "1 h 30 min"
func focusLength(_ seconds: TimeInterval) -> String {
    let m = max(1, Int((seconds / 60).rounded()))
    if m < 60 { return "\(m) min" }
    return m % 60 == 0 ? "\(m / 60) h" : "\(m / 60) h \(m % 60) min"
}

/// Lock Screen banner (and StandBy, which scales this same view up).
struct FocusBannerView: View {
    var attributes: FocusActivityAttributes
    var state: FocusActivityAttributes.ContentState
    var phase: FocusPhase

    private var range: ClosedRange<Date> { state.startDate...max(state.startDate, state.endDate) }
    private func time(_ d: Date) -> String { d.formatted(date: .omitted, time: .shortened) }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 8) {
                VStack(alignment: .leading, spacing: 4) {
                    LALabel(text: topLabel)
                    big
                }
                Spacer(minLength: 0)
                VStack(alignment: .trailing, spacing: 2) {
                    LALabel(text: attributes.sideLabel, color: attributes.badge != nil ? LAPalette.yellow : LAPalette.muted)
                    ring
                }
            }
            bottom
        }
        .padding(18)
        .foregroundStyle(.white)
    }

    private var topLabel: String {
        switch phase {
        case .running: (attributes.badge != nil ? "Planned" : "Focus") + " · ends " + time(state.endDate)
        case .stopped: "Focus · stopped at " + time(state.endDate)
        case .done: "Focus · done " + time(state.endDate)
        }
    }

    @ViewBuilder private var big: some View {
        switch phase {
        case .running:
            Text(timerInterval: range, countsDown: true)
                .font(.focusNumber(48)).tracking(-0.5).monospacedDigit()
                .lineLimit(1).minimumScaleFactor(0.7)
        case .stopped, .done:
            Text(focusLength(state.endDate.timeIntervalSince(state.startDate)))
                .font(.focusNumber(48)).tracking(-0.5).lineLimit(1).minimumScaleFactor(0.7)
        }
    }

    @ViewBuilder private var ring: some View {
        switch phase {
        case .running: LARewardRing(reward: attributes.shownReward, range: range)
        case .stopped: LARewardRing(reward: attributes.shownReward, fraction: state.developed ?? 0)
        case .done: LARewardRing(reward: attributes.shownReward, fraction: 1, holo: true)
        }
    }

    @ViewBuilder private var bottom: some View {
        switch phase {
        case .running:
            LARuler(minutes: Int((range.upperBound.timeIntervalSince(range.lowerBound) / 60).rounded()), range: range)
        case .stopped:
            Text(stoppedLine).font(.system(size: 14)).foregroundStyle(.white.opacity(0.7)).lineLimit(1)
        case .done:
            Text(doneLine).font(.system(size: 14)).foregroundStyle(.white.opacity(0.7)).lineLimit(1)
        }
    }

    private var stoppedLine: String {
        let name = attributes.shownReward.name.lowercased()
        guard let d = state.developed, state.endDate.timeIntervalSince(state.startDate) >= Double(FocusReward.minimumMinutesForUnfinished * 60)
        else { return "Stopped early. See you next block." }
        return "Nice start. The \(name) stays \(Int((d * 100).rounded()))% developed."
    }

    private var doneLine: String {
        if let badge = attributes.badge { return "\(badge) is ready. Open to collect it." }
        if state.endDate.timeIntervalSince(state.startDate) < Double(FocusReward.minimumMinutes * 60) {
            return "Done. Blocks of \(FocusReward.minimumMinutes) min or more develop a sticker."
        }
        return "Your \(attributes.shownReward.name.lowercased()) is ready. Open to collect it."
    }
}

// MARK: - Countdown

/// Countdown banner: label, D-count, a live "time left" line, the burst sticker and progress since it was set.
/// The D-count is drawn when the activity renders; `CountdownActivityController.refresh()` re-renders it
/// when the app opens or the daily wallpaper Shortcut runs, and the activity goes stale at midnight.
struct CountdownBannerView: View {
    var title: String
    var targetDate: Date
    var startDate: Date
    var now: Date = .now

    private var countdown: Countdown { Countdown(title: title, targetDate: targetDate, startDate: startDate, category: .exam) }
    private var days: Int { countdown.daysLeft(from: now) }

    private var label: String {
        let name = title.components(separatedBy: " · ").first ?? title
        return "\(name) · \(targetDate.formatted(.dateTime.month(.abbreviated).day()))"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center, spacing: 8) {
                VStack(alignment: .leading, spacing: 4) {
                    LALabel(text: label)
                    HStack(alignment: .firstTextBaseline, spacing: 12) {
                        Text(countdown.dLabel(from: now))
                            .font(.focusNumber(48)).tracking(-0.5).lineLimit(1).minimumScaleFactor(0.7)
                        if targetDate > now {
                            Text(targetDate, style: .relative)
                                .font(.system(size: 14)).foregroundStyle(.white.opacity(0.7))
                                .lineLimit(1).minimumScaleFactor(0.8)
                        }
                    }
                }
                Spacer(minLength: 0)
                BurstSticker(text: days > 0 ? "\(days)" : "D", size: 60)
            }
            // A plain bar, not ProgressView(timerInterval:): that view never finishes its first layout
            // inside a scaleEffect, which blanked every in-app Lock Screen preview.
            Capsule().fill(LAPalette.track).frame(height: 4)
                .overlay(alignment: .leading) {
                    GeometryReader { g in Capsule().fill(LAPalette.red).frame(width: g.size.width * countdown.progress(at: now)) }
                }
        }
        .padding(18)
        .foregroundStyle(.white)
    }
}
