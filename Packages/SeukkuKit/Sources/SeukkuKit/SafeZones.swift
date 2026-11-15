import CoreGraphics

/// Regions of the iOS Lock Screen that the system draws over the wallpaper.
/// Rects are normalized (0...1) against a 402×874 pt reference screen (iPhone 16 Pro),
/// matching the dashed guides in the Figma Studio frame.
public enum SafeZone: String, CaseIterable, Sendable {
    case clock, widgets, liveActivity

    public var title: String {
        switch self {
        case .clock: "CLOCK — keep clear"
        case .widgets: "WIDGETS (live)"
        case .liveActivity: "LIVE ACTIVITY"
        }
    }
}

public enum SafeZones {
    public static let referenceSize = CGSize(width: 402, height: 874)

    private static func n(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> CGRect {
        CGRect(x: x / referenceSize.width, y: y / referenceSize.height,
               width: w / referenceSize.width, height: h / referenceSize.height)
    }

    public static func rect(for zone: SafeZone) -> CGRect {
        switch zone {
        case .clock: n(26, 52, 350, 156)
        case .widgets: n(26, 210, 350, 84)
        case .liveActivity: n(16, 672, 370, 104)
        }
    }

    /// Zones that a normalized rect overlaps by more than `threshold` of its own area.
    public static func overlaps(_ frame: CGRect, threshold: CGFloat = 0.15) -> [SafeZone] {
        let area = frame.width * frame.height
        guard area > 0 else { return [] }
        return SafeZone.allCases.filter { zone in
            let i = frame.intersection(rect(for: zone))
            return !i.isNull && (i.width * i.height) / area > threshold
        }
    }

    /// Nudges a rect's center down/up so it no longer covers the clock or widgets.
    public static func nudgedOutOfClock(_ frame: CGRect) -> CGPoint {
        var center = CGPoint(x: frame.midX, y: frame.midY)
        let blocked = rect(for: .clock).union(rect(for: .widgets))
        if frame.intersects(blocked) {
            center.y = blocked.maxY + frame.height / 2 + 0.01
        }
        return center
    }
}
