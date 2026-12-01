import SwiftUI

/// Develop-as-you-focus (design/FOCUS_TIMER.md §13.3): you pick the sticker you're working for before a
/// block starts, and it develops like an instant photo while the block runs.
///
/// We can't prove someone focused, so the rules reward showing up honestly and keep gaming boring:
/// - A finished block of at least 10 minutes gives the full sticker, with a holo foil rim (H4).
/// - At most 4 full stickers a day; after that blocks still run but give nothing new.
/// - Ending early after at least 5 minutes keeps the sticker half-developed, as a memory, not a penalty.
public struct FocusReward: Codable, Hashable, Sendable {
    public var shape: StarterSticker
    public var tint: String          // palette name or hex

    public init(shape: StarterSticker, tint: String) { self.shape = shape; self.tint = tint }

    /// The stickers you can work for.
    public static let choices: [FocusReward] = [
        FocusReward(shape: .star, tint: "FFD51F"),
        FocusReward(shape: .heart, tint: "FF0099"),
        FocusReward(shape: .cloud, tint: "A0C4FF"),
        FocusReward(shape: .mug, tint: "CDB4FF"),
    ]
    public static let `default` = choices[0]

    /// The sticker picked last, kept in the App Group so a block started from the widget develops it too.
    public static let defaultsKey = "focusReward"
    public static var preferred: FocusReward {
        guard let data = UserDefaults(suiteName: SharedStore.appGroupID)?.data(forKey: defaultsKey),
              let r = try? JSONDecoder().decode(FocusReward.self, from: data) else { return .default }
        return r
    }
    public func savePreferred() {
        UserDefaults(suiteName: SharedStore.appGroupID)?.set(try? JSONEncoder().encode(self), forKey: Self.defaultsKey)
    }

    public var name: String {
        switch shape {
        case .star: "Star"
        case .heart: "Heart"
        case .cloud: "Cloud"
        case .mug: "Mug"
        }
    }

    // MARK: Rules

    public static let minimumMinutes = 10
    public static let minimumMinutesForUnfinished = 5
    public static let dailyCap = 4

    public enum Outcome: Equatable, Sendable {
        /// A finished block: the full sticker with the holo rim.
        case full(FocusReward)
        /// Ended early but long enough: the sticker as far as it developed (0…1).
        case unfinished(FocusReward, developed: Double)
        /// Too short, or today's cap is reached.
        case nothing(reason: String)
    }

    /// What a block earns. `fullToday` is how many full stickers were already given today.
    public static func outcome(for session: FocusSession, at now: Date, fullToday: Int) -> Outcome {
        let reward = session.reward ?? .default
        let spent = session.spent(at: now)
        let developed = developed(session, at: now)
        // Finished means the whole committed time was spent: a block cut short with the ruler only "finishes" early.
        if session.isComplete(at: now), developed >= 1 {
            guard session.committed >= minimumMinutes else { return .nothing(reason: "Blocks of \(minimumMinutes) min or more develop a sticker.") }
            guard fullToday < dailyCap else { return .nothing(reason: "That's \(dailyCap) stickers today. This block still counts.") }
            return .full(reward)
        }
        guard spent >= Double(minimumMinutesForUnfinished * 60), session.endedEarlyAt != nil || session.isComplete(at: now) else {
            return .nothing(reason: "")
        }
        return .unfinished(reward, developed: developed)
    }

    // MARK: Developing

    /// How far the sticker has developed: time spent out of the time committed to (0…1).
    public static func developed(_ session: FocusSession, at now: Date) -> Double {
        let committed = Double(session.committed * 60)
        guard committed > 0 else { return 1 }
        return min(1, max(0, session.spent(at: now) / committed))
    }

    public enum Stage: Int, Comparable, Sendable {
        case blank, outline, colour, holo
        public static func < (a: Stage, b: Stage) -> Bool { a.rawValue < b.rawValue }
    }

    /// 0–25% a blank dashed shape, 25–50% the outline, 50–100% the colour fills in, done = holo rim.
    public static func stage(_ developed: Double) -> Stage {
        switch developed {
        case ..<0.25: .blank
        case ..<0.5: .outline
        case ..<1: .colour
        default: .holo
        }
    }
}

/// The sticker at any point of developing. `developed` 1 with `holo` shows the finished sticker with its foil rim.
public struct DevelopingSticker: View {
    public var shape: StarterSticker
    public var tint: Color
    public var developed: Double
    public var holo: Bool

    public init(_ shape: StarterSticker, tint: Color, developed: Double, holo: Bool = false) {
        self.shape = shape; self.tint = tint; self.developed = developed; self.holo = holo
    }

    public var body: some View {
        let stage = FocusReward.stage(developed)
        GeometryReader { geo in
            let w = min(geo.size.width, geo.size.height)
            let line = 6 * w / 96
            ZStack {
                if stage == .blank {
                    // A sticker-shaped hole in the paper: dashed, waiting.
                    StickerShape(shape)
                        .stroke(Theme.ink.opacity(0.25), style: StrokeStyle(lineWidth: max(1, line / 3), lineJoin: .round, dash: [line, line * 0.8]))
                } else {
                    StickerShape(shape).stroke(.white, style: StrokeStyle(lineWidth: line * 2, lineJoin: .round))
                    StickerShape(shape).fill(.white, style: FillStyle(eoFill: shape == .mug))
                    StickerShape(shape).fill(tint.opacity(colourOpacity), style: FillStyle(eoFill: shape == .mug))
                    if stage == .outline {
                        StickerShape(shape).stroke(Theme.ink.opacity(0.5), style: StrokeStyle(lineWidth: max(1, line / 3), lineJoin: .round))
                    }
                    if holo && stage == .holo {
                        // H4 foil rim: holo in one zone only, the print stays solid (design guide §8.2).
                        StickerShape(shape)
                            .stroke(AngularGradient(colors: [Color(hex: "FF9AD5"), Color(hex: "9AD0FF"), Color(hex: "B8FFCF"), Color(hex: "FFF59A"), Color(hex: "FF9AD5")], center: .center),
                                    style: StrokeStyle(lineWidth: line * 0.9, lineJoin: .round))
                            .padding(-line * 0.55)
                    }
                }
            }
            .padding(line)
            .frame(width: geo.size.width, height: geo.size.height)
            .shadow(color: Theme.ink.opacity(stage == .blank ? 0 : 0.18), radius: 3, y: 3)
            .animation(.easeInOut(duration: 0.6), value: stage)
        }
        .aspectRatio(1, contentMode: .fit)
    }

    /// The colour fades in over the second half of the block.
    private var colourOpacity: Double {
        switch FocusReward.stage(developed) {
        case .blank, .outline: 0.08
        case .colour: 0.2 + 0.8 * (developed - 0.5) / 0.5
        case .holo: 1
        }
    }
}
