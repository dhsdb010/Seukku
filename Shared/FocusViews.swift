import SwiftUI
import SeukkuKit

/// Focus timer colours (MTA rulebook: one red, on black for the running faces).
enum FocusPalette {
    static let red = Color(hex: "FF0000")
    static let face = Color(hex: "F5F5F5")
    static let ink = Color(hex: "000000")
}

extension Font {
    /// Timer numbers: SF Pro Bold, the shipping face behind Figma's Inter Bold stand-in (CLAUDE.md fonts).
    static func focusNumber(_ size: CGFloat) -> Font { .system(size: size, weight: .bold) }
}

/// Live Activity body on the Lock Screen. StandBy scales this same view to full screen.
/// iOS ticks the ring and the time itself, so nothing is pushed while it runs.
struct FocusBannerView: View {
    var startDate: Date
    var endDate: Date
    var endedEarly: Bool

    var body: some View {
        HStack(spacing: 16) {
            ZStack {
                if endedEarly {
                    Circle().stroke(FocusPalette.red.opacity(0.35), lineWidth: 6)
                } else {
                    ProgressView(timerInterval: startDate...endDate, countsDown: true) { EmptyView() } currentValueLabel: { EmptyView() }
                        .progressViewStyle(.circular)
                        .tint(FocusPalette.red)
                }
            }
            .frame(width: 52, height: 52)

            VStack(alignment: .leading, spacing: 2) {
                Text(endedEarly ? "FOCUS · STOPPED" : "FOCUS · ENDS \(endDate.formatted(date: .omitted, time: .shortened))")
                    .font(.system(size: 12, weight: .semibold)).tracking(0.8)
                    .foregroundStyle(.white.opacity(0.7))
                if endedEarly {
                    Text("Stopped at \(Int(Date.now.timeIntervalSince(startDate) / 60)) min. Nice start.")
                        .font(.system(size: 17, weight: .semibold)).foregroundStyle(.white)
                } else {
                    Text(timerInterval: startDate...endDate, countsDown: true)
                        .font(.focusNumber(40)).tracking(-0.4).monospacedDigit()
                        .foregroundStyle(.white)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 16)
    }
}
