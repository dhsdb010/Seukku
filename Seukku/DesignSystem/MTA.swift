import SwiftUI
import SeukkuKit

// v0.5 MTA building blocks (design/MTA_DESIGN_GUIDE.md, Figma page "v0.5 MTA").
// Screens move to these one at a time; the v0.2 Swiss pieces in Components.swift stay for the rest.

enum MTA {
    // MARK: Colour
    static let offWhite = Color(hex: "F5F5F5")
    static let newBlue = Color(hex: "0050EA")
    static let red = Color(hex: "FF0000")
    static let pink = Color(hex: "FF0099")
    static let yellow = Color(hex: "FFD51F")
    static let ink = Color.black
    static let inkSoft = Color(hex: "404040")
    static let divider = Color.black.opacity(0.12)

    // MARK: Grid: 4 columns, 30 margins, 15 gutters
    static let margin: CGFloat = 30
    static let gutter: CGFloat = 15
    static let columns = 4

    static func span(_ n: Int, in width: CGFloat) -> CGFloat {
        let col = (width - 2 * margin - CGFloat(columns - 1) * gutter) / CGFloat(columns)
        return CGFloat(n) * col + CGFloat(n - 1) * gutter
    }

    static let cardRadius: CGFloat = 20
}

extension View {
    /// MTA section label: 11 Bold caps.
    func mtaLabel(_ color: Color = MTA.ink) -> some View {
        font(.system(size: 11, weight: .bold)).textCase(.uppercase).foregroundStyle(color)
    }
}

/// The route-bullet circle: one letter on a line colour.
struct RouteBullet: View {
    var letter: String
    var color: Color
    var size: CGFloat = 28
    var foreground: Color = .white

    var body: some View {
        Text(letter)
            .font(.system(size: size / 2, weight: .bold))
            .foregroundStyle(foreground)
            .frame(width: size, height: size)
            .background(Circle().fill(color))
            .accessibilityHidden(true)
    }
}

/// Black stat card: bullet, 48 Bold number, caps label, one subline.
struct MTAStatCard: View {
    var letter: String
    var color: Color
    var value: String
    var label: String
    var subline: String
    var letterColor: Color = .white

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            RouteBullet(letter: letter, color: color, size: 24, foreground: letterColor)
            Spacer(minLength: 8)
            Text(value)
                .font(.system(size: 48, weight: .bold)).tracking(-0.48).monospacedDigit()
                .lineLimit(1).minimumScaleFactor(0.5)
            Text(label).mtaLabel(.white).lineLimit(1).padding(.top, 2)
            Text(subline).font(.system(size: 14)).foregroundStyle(.white.opacity(0.85))
                .lineLimit(1).minimumScaleFactor(0.8).padding(.top, 5)
        }
        .foregroundStyle(.white)
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(RoundedRectangle(cornerRadius: MTA.cardRadius).fill(MTA.ink))
        .accessibilityElement(children: .combine)
    }
}

/// A row in a white MTA list card: bullet, title, subtitle, chevron.
struct MTAListRow: View {
    var letter: String
    var color: Color
    var letterColor: Color = .white
    var title: String
    var subtitle: String
    var divider = false
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                RouteBullet(letter: letter, color: color, foreground: letterColor)
                VStack(alignment: .leading, spacing: 1) {
                    Text(title).font(.system(size: 16, weight: .semibold)).foregroundStyle(MTA.ink)
                    Text(subtitle).font(.system(size: 14)).foregroundStyle(MTA.inkSoft)
                }
                .lineLimit(1)
                Spacer(minLength: 8)
                Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(MTA.inkSoft)
            }
            .padding(.horizontal, 18)
            .frame(minHeight: 56)
            .overlay(alignment: .top) {
                if divider { Rectangle().fill(MTA.divider).frame(height: 1).padding(.horizontal, 16) }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// White list card. Rows after the first pass `divider: true` for the 1 pt rule above them.
struct MTAListCard<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        VStack(spacing: 0) { content }
        .background(RoundedRectangle(cornerRadius: MTA.cardRadius).fill(.white))
    }
}

/// New Blue primary button: 56 tall, full width, 17 Semibold.
struct MTAPrimaryButton: View {
    var title: String
    var fill: Color = MTA.newBlue
    var action: () -> Void
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity, minHeight: 56)
                .background(Capsule().fill(fill.opacity(isEnabled ? 1 : 0.4)))
        }
        .buttonStyle(.plain)
    }
}

/// Text action in New Blue (16 Medium), 44 pt hit area.
struct MTALinkButton: View {
    var title: String
    var action: () -> Void
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        Button(action: action) {
            Text(title).font(.system(size: 16, weight: .medium))
                .foregroundStyle(MTA.newBlue.opacity(isEnabled ? 1 : 0.4))
                .frame(minHeight: 44).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// Black hint pill (Studio): message on the left, bold action on the right.
struct MTAHintPill: View {
    var message: String
    var actionTitle: String
    var systemImage: String? = nil
    var action: () -> Void

    var body: some View {
        HStack(spacing: 8) {
            if let systemImage { Image(systemName: systemImage).foregroundStyle(MTA.yellow) }
            Text(message).font(.system(size: 14, weight: .medium)).lineLimit(1).minimumScaleFactor(0.8)
            Spacer(minLength: 8)
            Button(action: action) {
                Text(actionTitle).font(.system(size: 14, weight: .bold)).frame(minHeight: 44).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 20)
        .frame(height: 44)
        .background(Capsule().fill(MTA.ink))
    }
}

/// MTA toolbar cell: 22 pt icon, 11 Medium label.
struct MTAToolButton: View {
    var title: String
    var systemImage: String
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 8) {
                Image(systemName: systemImage).font(.system(size: 20)).frame(height: 24)
                Text(title).font(.system(size: 11, weight: .medium))
            }
            .foregroundStyle(MTA.ink)
            .frame(maxWidth: .infinity, minHeight: 56)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
