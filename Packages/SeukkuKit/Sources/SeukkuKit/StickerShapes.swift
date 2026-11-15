import SwiftUI

/// Vector paths for the starter stickers, drawn in a 100×100 design space (same paths as the Figma components).
public struct StickerShape: Shape {
    public let kind: StarterSticker
    public init(_ kind: StarterSticker) { self.kind = kind }

    public func path(in rect: CGRect) -> Path {
        let sx = rect.width / 100, sy = rect.height / 100
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: rect.minX + x * sx, y: rect.minY + y * sy) }
        var path = Path()
        switch kind {
        case .star:
            let pts: [(CGFloat, CGFloat)] = [(50, 6), (62, 37), (95, 38), (69, 58), (78, 91), (50, 72), (22, 91), (31, 58), (5, 38), (38, 37)]
            path.move(to: p(pts[0].0, pts[0].1))
            for pt in pts.dropFirst() { path.addLine(to: p(pt.0, pt.1)) }
            path.closeSubpath()
        case .heart:
            path.move(to: p(50, 88))
            path.addCurve(to: p(6, 32), control1: p(20, 66), control2: p(6, 50))
            path.addCurve(to: p(30, 8), control1: p(6, 18), control2: p(17, 8))
            path.addCurve(to: p(50, 20), control1: p(39, 8), control2: p(46, 13))
            path.addCurve(to: p(70, 8), control1: p(54, 13), control2: p(61, 8))
            path.addCurve(to: p(94, 32), control1: p(83, 8), control2: p(94, 18))
            path.addCurve(to: p(50, 88), control1: p(94, 50), control2: p(80, 66))
            path.closeSubpath()
        case .cloud:
            path.move(to: p(28, 78))
            path.addCurve(to: p(6, 57), control1: p(14, 78), control2: p(6, 68))
            path.addCurve(to: p(26, 38), control1: p(6, 46), control2: p(15, 38))
            path.addCurve(to: p(53, 14), control1: p(28, 24), control2: p(39, 14))
            path.addCurve(to: p(80, 37), control1: p(67, 14), control2: p(78, 24))
            path.addCurve(to: p(96, 57), control1: p(90, 39), control2: p(96, 47))
            path.addCurve(to: p(76, 78), control1: p(96, 68), control2: p(88, 78))
            path.closeSubpath()
        case .mug:
            path.move(to: p(20, 36))
            path.addLine(to: p(70, 36))
            path.addLine(to: p(70, 70))
            path.addCurve(to: p(51, 88), control1: p(70, 81), control2: p(62, 88))
            path.addLine(to: p(39, 88))
            path.addCurve(to: p(20, 70), control1: p(28, 88), control2: p(20, 81))
            path.closeSubpath()
            // handle (a ring drawn as an outer + inner contour, filled even-odd)
            path.move(to: p(70, 44))
            path.addCurve(to: p(70, 70), control1: p(88, 44), control2: p(88, 70))
            path.addLine(to: p(70, 62))
            path.addCurve(to: p(70, 52), control1: p(80, 62), control2: p(80, 52))
            path.closeSubpath()
        }
        return path
    }
}

/// A die-cut sticker: white outline under a colored fill, with a soft shadow.
public struct StickerView: View {
    public let kind: StarterSticker
    public let tint: Color
    public var outline: CGFloat

    public init(_ kind: StarterSticker, tint: Color, outline: CGFloat = 6) {
        self.kind = kind
        self.tint = tint
        self.outline = outline
    }

    public static func defaultTint(_ kind: StarterSticker) -> Color {
        switch kind {
        case .star: Theme.butter
        case .heart: Theme.accentPink
        case .cloud: Theme.sky
        case .mug: Theme.lilac
        }
    }

    public var body: some View {
        GeometryReader { geo in
            let w = min(geo.size.width, geo.size.height)
            let line = outline * w / 96
            ZStack {
                StickerShape(kind)
                    .stroke(.white, style: StrokeStyle(lineWidth: line * 2, lineJoin: .round))
                StickerShape(kind).fill(.white, style: FillStyle(eoFill: kind == .mug))
                StickerShape(kind).fill(tint, style: FillStyle(eoFill: kind == .mug))
            }
            .padding(line)
            .frame(width: geo.size.width, height: geo.size.height)
            .shadow(color: Theme.ink.opacity(0.18), radius: 3, y: 3)
        }
        .aspectRatio(1, contentMode: .fit)
    }
}

/// Handwritten word sticker on a white label.
public struct WordStickerView: View {
    public let text: String
    public var size: CGFloat
    public init(_ text: String, size: CGFloat = 22) {
        self.text = text
        self.size = size
    }

    public var body: some View {
        Text(text)
            .font(.handwritten(size))
            .foregroundStyle(Theme.ink)
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, size * 0.64)
            .padding(.vertical, size * 0.27)
            .background(RoundedRectangle(cornerRadius: 10).fill(.white))
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(.white, lineWidth: 4))
            .shadow(color: Theme.ink.opacity(0.18), radius: 3, y: 3)
    }
}

/// Washi tape strip with zig-zag ends.
public struct TapeShape: Shape {
    public init() {}
    public func path(in r: CGRect) -> Path {
        var p = Path()
        let t: CGFloat = r.height / 6, n = 6
        p.move(to: CGPoint(x: r.minX, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX, y: r.minY))
        for i in 1...n {
            let x = i % 2 == 1 ? r.maxX - t * 0.6 * 1.6 : r.maxX
            p.addLine(to: CGPoint(x: x, y: r.minY + CGFloat(i) * r.height / CGFloat(n)))
        }
        p.addLine(to: CGPoint(x: r.minX, y: r.maxY))
        for i in stride(from: n - 1, through: 0, by: -1) {
            let x = i % 2 == 1 ? r.minX + t * 0.6 * 1.6 : r.minX
            p.addLine(to: CGPoint(x: x, y: r.minY + CGFloat(i) * r.height / CGFloat(n)))
        }
        p.closeSubpath()
        return p
    }
}
