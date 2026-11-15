import SwiftUI
import SeukkuKit

// SwiftUI versions of the Figma components (Button/Primary, Chip, Tool Button, cards, toggles).

struct PrimaryButton: View {
    var title: String
    var fill: Color = Theme.ink
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 16)
                .background(Capsule().fill(fill))
        }
        .buttonStyle(.plain)
    }
}

struct GhostButton: View {
    var title: String
    var onDark = false
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(onDark ? .white : Theme.ink)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 15)
                .overlay(Capsule().stroke(onDark ? .white.opacity(0.6) : Theme.ink, lineWidth: 1.5))
        }
        .buttonStyle(.plain)
    }
}

struct ChipView: View {
    var title: String
    var isSelected = false
    var action: () -> Void = {}

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(isSelected ? .white : Theme.ink)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(Capsule().fill(isSelected ? Theme.ink : Theme.surface))
                .overlay(Capsule().stroke(isSelected ? .clear : Theme.line, lineWidth: 1))
        }
        .buttonStyle(.plain)
    }
}

struct ToolButton: View {
    var title: String
    var systemImage: String
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Image(systemName: systemImage).font(.system(size: 20, weight: .regular)).frame(height: 24)
                Text(title).font(.system(size: 11, weight: .medium)).foregroundStyle(Theme.inkMuted)
            }
            .foregroundStyle(Theme.ink)
            .frame(width: 58)
            .padding(.vertical, 6)
        }
        .buttonStyle(.plain)
    }
}

/// White rounded card used for grouped rows.
struct CardStack<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        VStack(spacing: 0) { content }
            .background(RoundedRectangle(cornerRadius: Theme.Radius.md).fill(Theme.surface))
    }
}

struct CardRow<Trailing: View>: View {
    var title: String
    var subtitle: String?
    @ViewBuilder var trailing: Trailing

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(size: 16, weight: .medium)).foregroundStyle(Theme.ink)
                if let subtitle {
                    Text(subtitle).font(.system(size: 13)).foregroundStyle(Theme.inkMuted).fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 0)
            trailing
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }
}

struct RowDivider: View {
    var body: some View { Rectangle().fill(Theme.line).frame(height: 1) }
}

struct SectionLabel: View {
    var text: String
    var body: some View {
        Text(text).font(.system(size: 13, weight: .semibold)).foregroundStyle(Theme.inkMuted)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Mint toggle from the Figma "Toggle on/off" frames.
struct MintToggleStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Button { configuration.isOn.toggle() } label: {
            Capsule()
                .fill(configuration.isOn ? Theme.mint : Theme.line)
                .frame(width: 51, height: 31)
                .overlay(alignment: configuration.isOn ? .trailing : .leading) {
                    Circle().fill(.white).frame(width: 27, height: 27).padding(2)
                        .shadow(color: .black.opacity(0.15), radius: 2, y: 2)
                }
                .animation(.snappy(duration: 0.2), value: configuration.isOn)
        }
        .buttonStyle(.plain)
        .accessibilityValue(configuration.isOn ? "On" : "Off")
    }
}

extension View {
    /// Draws a view designed at `size` points, scaled by `s`, occupying the scaled size in layout.
    func scaledDesign(_ s: CGFloat, size: CGSize) -> some View {
        frame(width: size.width, height: size.height)
            .scaleEffect(s, anchor: .topLeading)
            .frame(width: size.width * s, height: size.height * s, alignment: .topLeading)
    }
}
