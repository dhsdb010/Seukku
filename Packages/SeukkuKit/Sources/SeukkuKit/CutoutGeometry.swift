import CoreGraphics

/// Crop shapes for photos that have no clear object (and the "Shape" finish).
public enum StickerShapeStyle: String, CaseIterable, Sendable, Codable {
    case circle, stamp, ticket

    public var displayName: String {
        switch self {
        case .circle: "Circle"
        case .stamp: "Stamp"
        case .ticket: "Ticket"
        }
    }
}

/// Pure geometry behind `StickerCutoutService`. No Vision or Core Image here, so it is unit-testable.
/// Sizes follow the sticker rule grid (MTA guide §8.1): 280 canvas, 220 sticker box, 8 pt white cut margin.
enum CutoutGeometry {
    /// Sticker box as a fraction of the square canvas (220 / 280).
    static let boxFraction: CGFloat = 220.0 / 280.0
    /// White cut margin as a fraction of the sticker box (8 / 220).
    static let edgeFraction: CGFloat = 8.0 / 220.0

    struct LabelStats: Equatable {
        var count = 0
        var minX = Int.max, minY = Int.max, maxX = -1, maxY = -1

        /// Bounds in normalized coordinates, top-left origin.
        func normalizedBounds(width: Int, height: Int) -> CGRect {
            CGRect(x: CGFloat(minX) / CGFloat(width), y: CGFloat(minY) / CGFloat(height),
                   width: CGFloat(maxX - minX + 1) / CGFloat(width), height: CGFloat(maxY - minY + 1) / CGFloat(height))
        }
    }

    /// Pixel count and bounds for every non-zero label in an 8-bit label map (row 0 = top).
    static func labelStats(bytes: [UInt8], width: Int, height: Int, bytesPerRow: Int) -> [UInt8: LabelStats] {
        var stats: [UInt8: LabelStats] = [:]
        for y in 0..<height {
            let row = y * bytesPerRow
            for x in 0..<width {
                let label = bytes[row + x]
                guard label != 0 else { continue }
                var s = stats[label, default: LabelStats()]
                s.count += 1
                s.minX = min(s.minX, x); s.maxX = max(s.maxX, x)
                s.minY = min(s.minY, y); s.maxY = max(s.maxY, y)
                stats[label] = s
            }
        }
        return stats
    }

    /// The label covering the most pixels (ties go to the lower label so the result is stable).
    static func largestLabel(_ stats: [UInt8: LabelStats]) -> UInt8? {
        stats.max { a, b in a.value.count == b.value.count ? a.key > b.key : a.value.count < b.value.count }?.key
    }

    /// Label under a normalized point (top-left origin). Points outside the map read as background (0).
    static func label(atNormalized p: CGPoint, bytes: [UInt8], width: Int, height: Int, bytesPerRow: Int) -> UInt8 {
        guard (0...1).contains(p.x), (0...1).contains(p.y) else { return 0 }
        let x = min(width - 1, Int(p.x * CGFloat(width)))
        let y = min(height - 1, Int(p.y * CGFloat(height)))
        return bytes[y * bytesPerRow + x]
    }

    /// Bounds (normalized, top-left origin) and centre of mass of an 8-bit coverage map.
    static func coverage(bytes: [UInt8], width: Int, height: Int, bytesPerRow: Int, threshold: UInt8 = 128) -> (bounds: CGRect, centroid: CGPoint)? {
        var minX = Int.max, minY = Int.max, maxX = -1, maxY = -1
        var sumX = 0.0, sumY = 0.0, total = 0.0
        for y in 0..<height {
            for x in 0..<width where bytes[y * bytesPerRow + x] >= threshold {
                minX = min(minX, x); maxX = max(maxX, x)
                minY = min(minY, y); maxY = max(maxY, y)
                sumX += Double(x) + 0.5; sumY += Double(y) + 0.5; total += 1
            }
        }
        guard total > 0 else { return nil }
        let w = CGFloat(width), h = CGFloat(height)
        let bounds = CGRect(x: CGFloat(minX) / w, y: CGFloat(minY) / h,
                            width: CGFloat(maxX - minX + 1) / w, height: CGFloat(maxY - minY + 1) / h)
        return (bounds, CGPoint(x: sumX / total / w, y: sumY / total / h))
    }

    /// Where the sticker content goes in a square canvas (top-left origin): scaled to fit the 220 box,
    /// with its main mass (`centroid`, normalized within the content) on the canvas centre, clamped inside the canvas.
    static func gridPlacement(contentSize: CGSize, centroid: CGPoint, canvas: CGFloat) -> CGRect {
        guard contentSize.width > 0, contentSize.height > 0 else { return .zero }
        let scale = canvas * boxFraction / max(contentSize.width, contentSize.height)
        let size = CGSize(width: contentSize.width * scale, height: contentSize.height * scale)
        var x = canvas / 2 - centroid.x * size.width
        var y = canvas / 2 - centroid.y * size.height
        x = min(max(x, 0), canvas - size.width)
        y = min(max(y, 0), canvas - size.height)
        return CGRect(origin: CGPoint(x: x, y: y), size: size)
    }

    /// Outline width (in source pixels) for a subject whose longest side is `side`, so that after
    /// fitting into the sticker box the white edge is exactly the 8 / 220 cut margin.
    static func outlineWidth(forSubjectSide side: CGFloat) -> CGFloat {
        side * edgeFraction / (1 - 2 * edgeFraction)
    }

    /// A centred square (or aspect-fit rectangle for paper) of the sticker box inside the canvas.
    static func stickerRect(canvas: CGFloat, aspect: CGFloat = 1) -> CGRect {
        let box = canvas * boxFraction
        let size = aspect >= 1 ? CGSize(width: box, height: box / aspect) : CGSize(width: box * aspect, height: box)
        return CGRect(x: (canvas - size.width) / 2, y: (canvas - size.height) / 2, width: size.width, height: size.height)
    }

    /// Outline of a shape sticker inside `rect`.
    static func shapePath(_ style: StickerShapeStyle, in rect: CGRect) -> CGPath {
        switch style {
        case .circle:
            return CGPath(ellipseIn: rect, transform: nil)
        case .stamp:
            // Perforated edge: half-circle bites evenly along all four sides.
            let base = CGPath(rect: rect, transform: nil)
            let bites = CGMutablePath()
            let perSide = 9
            let r = min(rect.width, rect.height) / CGFloat(perSide) / 3.2
            for i in 0..<perSide {
                let t = (CGFloat(i) + 0.5) / CGFloat(perSide)
                for c in [CGPoint(x: rect.minX + t * rect.width, y: rect.minY), CGPoint(x: rect.minX + t * rect.width, y: rect.maxY),
                          CGPoint(x: rect.minX, y: rect.minY + t * rect.height), CGPoint(x: rect.maxX, y: rect.minY + t * rect.height)] {
                    bites.addEllipse(in: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2))
                }
            }
            return base.subtracting(bites)
        case .ticket:
            let radius = min(rect.width, rect.height) * 0.08
            let base = CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)
            let notch = rect.height * 0.11
            let notches = CGMutablePath()
            for x in [rect.minX, rect.maxX] {
                notches.addEllipse(in: CGRect(x: x - notch, y: rect.midY - notch, width: notch * 2, height: notch * 2))
            }
            return base.subtracting(notches)
        }
    }

    /// Paper (document) sticker outline: a lightly rounded rectangle.
    static func paperPath(in rect: CGRect) -> CGPath {
        let radius = min(rect.width, rect.height) * 0.04
        return CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)
    }
}
