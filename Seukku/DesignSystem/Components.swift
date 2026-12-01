import SwiftUI
import SeukkuKit

// SwiftUI building blocks for the Swiss frame (design/SWISS_DESIGN_GUIDE.md).

// MARK: - Grid (§2)

/// 6-column grid: 24 pt margins, 12 pt gutters. Use `span(_:in:)` with `containerRelativeFrame`.
enum Grid {
    static let margin: CGFloat = 24
    static let gutter: CGFloat = 12
    static let columns = 6

    static func columnWidth(in width: CGFloat) -> CGFloat {
        (width - 2 * margin - CGFloat(columns - 1) * gutter) / CGFloat(columns)
    }

    /// Width of `n` columns plus the gutters between them.
    static func span(_ n: Int, in width: CGFloat) -> CGFloat {
        CGFloat(n) * columnWidth(in: width) + CGFloat(n - 1) * gutter
    }
}

// MARK: - Type styles (§4)
// Dynamic Type text styles so UI text follows the user's text-size setting.

extension View {
    /// 11 pt UPPERCASE Semibold label with +6% tracking, muted ink (or translucent white on dark screens).
    func swissLabel(onDark: Bool = false) -> some View {
        font(.caption2.weight(.semibold)).tracking(0.66).textCase(.uppercase)
            .foregroundStyle(onDark ? Color.white.opacity(0.7) : Theme.inkMuted)
    }
}

extension Font {
    /// Display: screen title (34 Bold).
    static let swissDisplay = Font.largeTitle.bold()
    /// Title: sheet / section title (22 Bold).
    static let swissTitle = Font.title2.bold()
}

/// Hero number (Gerstner: the number is the image). Rounded Black, tabular, flush-left.
struct HeroNumber: View {
    var text: String
    var size: CGFloat = 64
    var color: Color = Theme.ink
    var body: some View {
        Text(text)
            .font(.numeral(size))
            .monospacedDigit()
            .tracking(-size * 0.02)
            .foregroundStyle(color)
            .lineLimit(1)
            .minimumScaleFactor(0.5)
    }
}

/// Label + big number + unit, stacked flush-left.
struct StatBlock<Accessory: View>: View {
    var label: String
    var value: String
    var unit: String
    @ViewBuilder var accessory: Accessory

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label).swissLabel()
            HeroNumber(text: value)
            accessory
            Text(unit).font(.headline).foregroundStyle(Theme.ink)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

extension StatBlock where Accessory == EmptyView {
    init(label: String, value: String, unit: String) {
        self.init(label: label, value: value, unit: unit) { EmptyView() }
    }
}

/// Thin progress rule; the one pink accent on a screen.
struct ProgressRule: View {
    var progress: Double
    var body: some View {
        Rectangle().fill(Theme.line).frame(height: 3)
            .overlay(alignment: .leading) {
                GeometryReader { g in Rectangle().fill(Theme.accentPink).frame(width: g.size.width * progress) }
            }
            .accessibilityHidden(true)
    }
}

// MARK: - Buttons (§8)

/// Full-width primary action (one per screen). Ink fill by default; white on dark screens.
struct PrimaryButton: View {
    var title: String
    var fill: Color = Theme.ink
    var foreground: Color = .white
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.headline)
                .foregroundStyle(foreground)
                .frame(maxWidth: .infinity, minHeight: 52)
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
                .font(.headline)
                .foregroundStyle(onDark ? .white : Theme.ink)
                .frame(maxWidth: .infinity, minHeight: 52)
                .overlay(Capsule().stroke(onDark ? .white.opacity(0.6) : Theme.ink, lineWidth: 1.5))
        }
        .buttonStyle(.plain)
    }
}

/// Filter chip: 36 pt tall, 44 pt hit area; selected = ink fill (never accent).
struct ChipView: View {
    var title: String
    var isSelected = false
    /// Stretch to the width it's given (one grid column), so the chip's edges sit on the grid.
    var fills = false
    var action: () -> Void = {}

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.footnote.weight(.medium))
                .foregroundStyle(isSelected ? .white : Theme.ink)
                .padding(.horizontal, 12)
                .frame(maxWidth: fills ? .infinity : nil, minHeight: 36)
                .background(Capsule().fill(isSelected ? Theme.ink : Theme.surface))
                .overlay(Capsule().stroke(isSelected ? .clear : Theme.line, lineWidth: 1))
                .padding(.vertical, 4)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// Toolbar cell: icon 20 pt + 11 pt label, equal width.
struct ToolButton: View {
    var title: String
    var systemImage: String
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Image(systemName: systemImage).font(.system(size: 20, weight: .regular)).frame(height: 24)
                Text(title).font(.caption2.weight(.medium)).foregroundStyle(Theme.inkMuted)
            }
            .foregroundStyle(Theme.ink)
            .frame(maxWidth: .infinity, minHeight: 44)
            .padding(.vertical, 6)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Navigation (§5)

/// Navigation bar on the 6-column grid (design guide §5):
/// title on the screen's center axis, leading control at column 1, trailing control at column 6.
/// The title is overlaid rather than placed between spacers, so unequal side widths never push it off-center.
struct GridNavBar<Leading: View, Trailing: View>: View {
    var title: String
    var tint: Color = Theme.ink
    @ViewBuilder var leading: Leading
    @ViewBuilder var trailing: Trailing

    var body: some View {
        HStack(spacing: 0) {
            leading
            Spacer(minLength: Theme.Space.s16)
            trailing
        }
        .frame(height: 44)
        .overlay {
            Text(title)
                .font(.headline)
                .foregroundStyle(tint)
                .accessibilityAddTraits(.isHeader)
                .allowsHitTesting(false)
        }
        .padding(.horizontal, Grid.margin)
    }
}

extension GridNavBar where Trailing == EmptyView {
    init(title: String, tint: Color = Theme.ink, @ViewBuilder leading: () -> Leading) {
        self.init(title: title, tint: tint, leading: leading) { EmptyView() }
    }
}

/// Icon control whose glyph sits exactly on the 24 pt margin, with a 44 pt hit area extended inward.
struct NavIconButton: View {
    var systemImage: String
    var label: String
    var edge: HorizontalEdge = .leading
    var tint: Color = Theme.ink
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 18, weight: .medium))
                .foregroundStyle(tint)
                .frame(height: 44)
                .padding(edge == .leading ? .trailing : .leading, 20)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}

/// Plain text action: Semibold ink, right edge on the 24 pt margin, 44 pt hit area.
struct NavTextButton: View {
    var title: String
    var tint: Color = Theme.ink
    var action: () -> Void
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.headline)
                .foregroundStyle(tint.opacity(isEnabled ? 1 : 0.4))
                .frame(height: 44)
                .padding(.leading, 20)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Groups and rows

/// White card for grouped rows (radius 16).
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
                Text(title).font(.body).foregroundStyle(Theme.ink)
                if let subtitle {
                    Text(subtitle).font(.footnote).foregroundStyle(Theme.inkMuted).fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 0)
            trailing
        }
        .padding(.horizontal, 16)
        .frame(minHeight: 52)
        .padding(.vertical, 6)
    }
}

/// 1 pt divider starting at the text's left edge (16 pt inside the card), not the card edge.
struct RowDivider: View {
    var body: some View { Rectangle().fill(Theme.line).frame(height: 1).padding(.leading, 16) }
}

/// Section label: 24 pt above its group, 8 pt below.
struct SectionLabel: View {
    var text: String
    var body: some View {
        Text(text).swissLabel()
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, 16)
            .accessibilityAddTraits(.isHeader)
    }
}

/// Swiss toggle: ink when on (pastels are content-only, never UI state).
struct SwissToggleStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Button { configuration.isOn.toggle() } label: {
            Capsule()
                .fill(configuration.isOn ? Theme.ink : Theme.line)
                .frame(width: 51, height: 31)
                .overlay(alignment: configuration.isOn ? .trailing : .leading) {
                    Circle().fill(.white).frame(width: 27, height: 27).padding(2)
                        .shadow(color: .black.opacity(0.15), radius: 2, y: 2)
                }
                .animation(.snappy(duration: 0.2), value: configuration.isOn)
        }
        .buttonStyle(.plain)
        .accessibilityValue(configuration.isOn ? "On" : "Off")
        .accessibilityAddTraits(.isToggle)
    }
}

// MARK: - Layout helpers

/// Wraps children onto new lines (word stickers, chips).
struct FlowLayout: Layout {
    var spacing: CGFloat = 10
    var lineSpacing: CGFloat = 12

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        var x: CGFloat = 0, y: CGFloat = 0, lineHeight: CGFloat = 0, widest: CGFloat = 0
        for v in subviews {
            let s = v.sizeThatFits(.unspecified)
            if x > 0, x + s.width > maxWidth { y += lineHeight + lineSpacing; x = 0; lineHeight = 0 }
            x += s.width + spacing
            widest = max(widest, x - spacing)
            lineHeight = max(lineHeight, s.height)
        }
        return CGSize(width: min(widest, maxWidth), height: y + lineHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, lineHeight: CGFloat = 0
        for v in subviews {
            let s = v.sizeThatFits(.unspecified)
            if x > bounds.minX, x + s.width > bounds.maxX { y += lineHeight + lineSpacing; x = bounds.minX; lineHeight = 0 }
            v.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(s))
            x += s.width + spacing
            lineHeight = max(lineHeight, s.height)
        }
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

/// Keeps the swipe-back gesture working on pushed screens that hide the system bar for `GridNavBar`.
extension UINavigationController: @retroactive UIGestureRecognizerDelegate {
    override open func viewDidLoad() {
        super.viewDidLoad()
        interactivePopGestureRecognizer?.delegate = self
    }

    public func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        viewControllers.count > 1
    }
}
