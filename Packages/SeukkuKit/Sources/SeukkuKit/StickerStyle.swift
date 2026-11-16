import CoreImage
import CoreImage.CIFilterBuiltins
import UIKit

/// Finishes from the editing zone (IMAGE_TO_STICKER.md §3 step 7, MTA guide §8.2).
/// The three holo finishes are rewards, so the editor shows them locked until earned.
public enum StickerFinish: String, CaseIterable, Codable, Sendable {
    case plain, mono, puffy
    case glitterEdge, holoFilm, foilRim

    public var displayName: String {
        switch self {
        case .plain: "Plain"
        case .mono: "Mono"
        case .puffy: "Puffy"
        case .glitterEdge: "Glitter edge"
        case .holoFilm: "Holo film"
        case .foilRim: "Foil rim"
        }
    }

    public var isHolo: Bool { self == .glitterEdge || self == .holoFilm || self == .foilRim }
}

/// Everything the editing zone can change after the cutout. Pure data, so it is cheap to keep an undo history.
public struct StickerStyle: Codable, Hashable, Sendable {
    /// Border width in points on the 220 sticker box (the rule grid's default is 8).
    public var borderWidth: Double
    public var borderColor: String
    /// Rounded die-cut joins (dilate → blur → threshold). Off follows the outline exactly.
    public var smoothEdge: Bool
    public var finish: StickerFinish
    /// A short handwritten word under the sticker. Empty means none.
    public var text: String
    /// Degrees, clockwise.
    public var rotation: Double
    /// 0.6–1: how much of the sticker box the sticker fills.
    public var scale: Double

    public static let borderRange: ClosedRange<Double> = 0...20
    public static let rotationRange: ClosedRange<Double> = -30...30
    public static let scaleRange: ClosedRange<Double> = 0.6...1
    public static let textLimit = 18
    public static let borderColors = ["FFFFFF", "000000", "F5EBDC", "0050EA", "FF0099"]

    public init(borderWidth: Double = 8, borderColor: String = "FFFFFF", smoothEdge: Bool = true, finish: StickerFinish = .plain,
                text: String = "", rotation: Double = 0, scale: Double = 1) {
        self.borderWidth = borderWidth
        self.borderColor = borderColor
        self.smoothEdge = smoothEdge
        self.finish = finish
        self.text = text
        self.rotation = rotation
        self.scale = scale
    }

    /// Border in pixels for a subject whose longest side is `subjectSide` px, so it ends up `borderWidth`
    /// points wide once the bordered sticker is fitted into the 220 box.
    public func borderPixels(forSubjectSide subjectSide: CGFloat) -> CGFloat {
        let edge = CGFloat(min(borderWidth, StickerStyle.borderRange.upperBound)) / 220
        guard edge > 0 else { return 0 }
        return max(1, subjectSide * edge / (1 - 2 * edge))
    }
}

/// The lifted subject (alpha = the cutout), before any border or finish. Made once per photo by
/// `StickerCutoutService.source(from:)`; the editor re-styles it as often as it likes without Vision.
public struct StickerSource: @unchecked Sendable {
    public let image: CGImage
    public let kind: StickerCutout.Kind
    public let subjectCount: Int

    public init(image: CGImage, kind: StickerCutout.Kind, subjectCount: Int) {
        self.image = image
        self.kind = kind
        self.subjectCount = subjectCount
    }
}

/// Fast, Vision-free rendering of a `StickerSource` with a `StickerStyle`, fitted to the sticker rule grid.
public enum StickerStyler {
    public static func render(_ source: StickerSource, style: StickerStyle, canvas: CGFloat = 1024, textFont: UIFont? = nil) -> UIImage? {
        render(source.image, style: style, canvas: canvas, textFont: textFont)
    }

    public static func render(_ subjectImage: CGImage, style: StickerStyle, canvas S: CGFloat = 1024, textFont: UIFont? = nil) -> UIImage? {
        let ctx = CutoutPipeline.context
        let src = CIImage(cgImage: subjectImage)
        let e = src.extent
        let border = style.borderPixels(forSubjectSide: max(e.width, e.height))
        let pad = border * 2 + 4
        let canvasRect = e.insetBy(dx: -pad, dy: -pad)
        let clear = CIImage(color: .clear).cropped(to: canvasRect)
        let black = CIImage(color: .black).cropped(to: canvasRect)

        // Alpha → grayscale mask.
        let mask = src.applyingFilter("CIColorMatrix", parameters: [
            "inputRVector": CIVector(x: 0, y: 0, z: 0, w: 1), "inputGVector": CIVector(x: 0, y: 0, z: 0, w: 1),
            "inputBVector": CIVector(x: 0, y: 0, z: 0, w: 1), "inputAVector": CIVector(x: 0, y: 0, z: 0, w: 1),
        ]).composited(over: black).cropped(to: canvasRect)

        // Border mask.
        var edgeMask = mask
        if border > 0 {
            edgeMask = mask.applyingFilter("CIMorphologyMaximum", parameters: [kCIInputRadiusKey: border]).cropped(to: canvasRect)
            if style.smoothEdge {
                edgeMask = edgeMask
                    .applyingFilter("CIGaussianBlur", parameters: [kCIInputRadiusKey: border * 0.5]).cropped(to: canvasRect)
                    .applyingFilter("CIColorThreshold", parameters: ["inputThreshold": 0.5])
            }
        }

        let subject = finished(src, style: style, mask: mask, rect: canvasRect)
        let fill = borderFill(style, rect: canvasRect)
        let outline = fill.applyingFilter("CIBlendWithMask", parameters: [
            kCIInputBackgroundImageKey: clear, kCIInputMaskImageKey: edgeMask,
        ]).cropped(to: canvasRect)
        var sticker = subject.composited(over: outline).cropped(to: canvasRect)
        if style.finish == .puffy {
            // A soft drop shadow under the die-cut sells the "puffy" depth.
            let shadow = CIImage(color: CIColor(red: 0, green: 0, blue: 0, alpha: 0.28)).cropped(to: canvasRect)
                .applyingFilter("CIBlendWithMask", parameters: [kCIInputBackgroundImageKey: clear, kCIInputMaskImageKey: edgeMask])
                .applyingFilter("CIGaussianBlur", parameters: [kCIInputRadiusKey: max(2, border * 0.6)])
                .transformed(by: CGAffineTransform(translationX: 0, y: -max(2, border * 0.5)))
                .cropped(to: canvasRect)
            sticker = sticker.composited(over: shadow).cropped(to: canvasRect)
        }

        guard let placed = CutoutPipeline.placeOnGrid(sticker, coverageMask: edgeMask, in: canvasRect, canvas: S),
              let cg = ctx.createCGImage(placed, from: placed.extent, format: .RGBA8,
                                         colorSpace: CGColorSpace(name: CGColorSpace.sRGB)) else { return nil }
        return compose(cg, style: style, canvas: S, font: textFont)
    }

    // MARK: Finishes

    private static func finished(_ src: CIImage, style: StickerStyle, mask: CIImage, rect: CGRect) -> CIImage {
        let clear = CIImage(color: .clear).cropped(to: rect)
        switch style.finish {
        case .plain, .glitterEdge, .foilRim:
            return src
        case .mono:
            // Posterised to three grey tones, like a printed one-colour sticker.
            return src.applyingFilter("CIColorControls", parameters: [kCIInputSaturationKey: 0, kCIInputContrastKey: 1.15])
                .applyingFilter("CIColorPosterize", parameters: ["inputLevels": 3])
                .applyingFilter("CIBlendWithMask", parameters: [kCIInputBackgroundImageKey: clear, kCIInputMaskImageKey: mask])
                .cropped(to: rect)
        case .puffy:
            // A white sheen across the top third.
            let sheen = CIFilter.linearGradient()
            sheen.point0 = CGPoint(x: rect.midX, y: src.extent.maxY)
            sheen.point1 = CGPoint(x: rect.midX, y: src.extent.midY)
            sheen.color0 = CIColor(red: 1, green: 1, blue: 1, alpha: 0.45)
            sheen.color1 = CIColor(red: 1, green: 1, blue: 1, alpha: 0)
            let masked = (sheen.outputImage ?? clear).cropped(to: rect)
                .applyingFilter("CIBlendWithMask", parameters: [kCIInputBackgroundImageKey: clear, kCIInputMaskImageKey: mask])
            return masked.composited(over: src).cropped(to: rect)
        case .holoFilm:
            // A light rainbow film over the print; the print stays readable (holo in one zone only).
            let film = rainbow(in: rect, alpha: 0.32)
                .applyingFilter("CIBlendWithMask", parameters: [kCIInputBackgroundImageKey: clear, kCIInputMaskImageKey: mask])
            return film.composited(over: src).cropped(to: rect)
        }
    }

    private static func borderFill(_ style: StickerStyle, rect: CGRect) -> CIImage {
        switch style.finish {
        case .glitterEdge:
            return rainbow(in: rect, alpha: 1)
        case .foilRim:
            let g = CIFilter.linearGradient()
            g.point0 = CGPoint(x: rect.minX, y: rect.maxY)
            g.point1 = CGPoint(x: rect.maxX, y: rect.minY)
            g.color0 = CIColor(red: 0.93, green: 0.94, blue: 0.96)
            g.color1 = CIColor(red: 0.62, green: 0.65, blue: 0.70)
            return (g.outputImage ?? CIImage(color: .white)).cropped(to: rect)
        default:
            return CIImage(color: CIColor(color: UIColor(hex: style.borderColor))).cropped(to: rect)
        }
    }

    private static func rainbow(in rect: CGRect, alpha: CGFloat) -> CIImage {
        let a = CIFilter.linearGradient()
        a.point0 = CGPoint(x: rect.minX, y: rect.minY)
        a.point1 = CGPoint(x: rect.maxX, y: rect.maxY)
        a.color0 = CIColor(red: 1, green: 0.72, blue: 0.86, alpha: alpha)
        a.color1 = CIColor(red: 0.62, green: 0.86, blue: 1, alpha: alpha)
        let b = CIFilter.linearGradient()
        b.point0 = CGPoint(x: rect.maxX, y: rect.minY)
        b.point1 = CGPoint(x: rect.minX, y: rect.maxY)
        b.color0 = CIColor(red: 0.78, green: 1, blue: 0.80, alpha: alpha * 0.6)
        b.color1 = CIColor(red: 1, green: 0.95, blue: 0.70, alpha: alpha * 0.6)
        return (b.outputImage ?? CIImage.empty()).composited(over: a.outputImage ?? CIImage.empty()).cropped(to: rect)
    }

    // MARK: Adjust + text (Core Graphics, top-left origin)

    private static func compose(_ sticker: CGImage, style: StickerStyle, canvas S: CGFloat, font: UIFont?) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = false
        let words = String(style.text.trimmingCharacters(in: .whitespacesAndNewlines).prefix(StickerStyle.textLimit))
        // Leave room under the sticker for the words, inside the same 220 box.
        let fit = CGFloat(min(max(style.scale, StickerStyle.scaleRange.lowerBound), StickerStyle.scaleRange.upperBound)) * (words.isEmpty ? 1 : 0.82)
        let lift = words.isEmpty ? 0 : S * 0.06
        return UIGraphicsImageRenderer(size: CGSize(width: S, height: S), format: format).image { ctx in
            let cg = ctx.cgContext
            cg.saveGState()
            cg.translateBy(x: S / 2, y: S / 2 - lift)
            cg.rotate(by: CGFloat(style.rotation) * .pi / 180)
            cg.scaleBy(x: fit, y: fit)
            UIImage(cgImage: sticker).draw(in: CGRect(x: -S / 2, y: -S / 2, width: S, height: S))
            cg.restoreGState()

            guard !words.isEmpty else { return }
            let size = S * 0.062
            let f = font.map { $0.withSize(size) } ?? UIFont.systemFont(ofSize: size, weight: .bold)
            let text = NSAttributedString(string: words, attributes: [.font: f, .foregroundColor: UIColor.black])
            let t = text.size()
            let pill = CGRect(x: -t.width / 2 - size * 0.6, y: -t.height / 2 - size * 0.2, width: t.width + size * 1.2, height: t.height + size * 0.4)
            let box = S * CutoutGeometry.boxFraction
            cg.saveGState()
            cg.translateBy(x: S / 2, y: S / 2 + box / 2 - pill.height / 2 - S * 0.01)
            cg.rotate(by: -4 * .pi / 180)
            cg.setShadow(offset: CGSize(width: 0, height: S * 0.004), blur: S * 0.01, color: UIColor.black.withAlphaComponent(0.25).cgColor)
            UIColor.white.setFill()
            UIBezierPath(roundedRect: pill, cornerRadius: pill.height / 2).fill()
            cg.setShadow(offset: .zero, blur: 0)
            text.draw(at: CGPoint(x: -t.width / 2, y: -t.height / 2))
            cg.restoreGState()
        }
    }
}

extension UIColor {
    /// "0050EA" → color. Unknown strings fall back to white.
    convenience init(hex: String) {
        var v: UInt64 = 0
        guard Scanner(string: hex.trimmingCharacters(in: CharacterSet(charactersIn: "#"))).scanHexInt64(&v) else {
            self.init(white: 1, alpha: 1); return
        }
        self.init(red: CGFloat((v >> 16) & 0xFF) / 255, green: CGFloat((v >> 8) & 0xFF) / 255, blue: CGFloat(v & 0xFF) / 255, alpha: 1)
    }
}
