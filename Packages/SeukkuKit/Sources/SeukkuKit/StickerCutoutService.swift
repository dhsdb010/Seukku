import CoreImage
import CoreImage.CIFilterBuiltins
import UIKit
import Vision

/// A finished sticker plus how it was made.
public struct StickerCutout: Sendable {
    public enum Kind: Equatable, Sendable {
        /// Any object lifted with the Vision foreground mask.
        case subject
        /// A person, with the person-segmentation matte for cleaner hair and edges.
        case person
        /// Flat paper (ticket, receipt, note), straightened.
        case document
        /// No clear object, so the photo was cropped into a shape.
        case shape(StickerShapeStyle)
    }

    public let image: UIImage
    public let kind: Kind
    /// Objects Vision found in the photo (0 when it fell back to a shape or paper).
    public let subjectCount: Int
}

/// Turns a photo into a die-cut sticker entirely on-device (decided 2026-11-15, `design/IMAGE_TO_STICKER.md`):
///
/// 1. Vision foreground instance mask → pick one subject (tap point, else the biggest).
/// 2. People get the person-segmentation matte; flat paper gets document detection + perspective fix.
/// 3. Nothing found → a shape sticker (circle, stamp, ticket). It never fails silently.
/// 4. Matte clean-up (close small holes, soft 1 px edge) and a smooth white die-cut edge (dilate → blur → threshold).
/// 5. Fit to the sticker rule grid: 220 / 280 box, main mass on the centre, 8 / 220 white edge.
///
/// Vision masks are unreliable in the Simulator; check cutout quality on a device.
public struct StickerCutoutService: Sendable {
    public enum Mode: Equatable, Sendable {
        /// Subject → person → document → shape, whichever fits first.
        case auto
        case subject
        case person
        case document
        case shape(StickerShapeStyle)
    }

    public struct Options: Sendable {
        public var mode: Mode
        /// Normalized point in the photo (top-left origin) to choose one of several objects.
        public var tapPoint: CGPoint?
        public var fallbackShape: StickerShapeStyle
        /// Output is a square PNG of this size; the sticker sits in the 220 / 280 box inside it.
        public var canvasSize: CGFloat

        public init(mode: Mode = .auto, tapPoint: CGPoint? = nil, fallbackShape: StickerShapeStyle = .circle, canvasSize: CGFloat = 1024) {
            self.mode = mode
            self.tapPoint = tapPoint
            self.fallbackShape = fallbackShape
            self.canvasSize = canvasSize
        }
    }

    public enum CutoutError: Error, Equatable {
        case unreadableImage
        case renderFailed
    }

    public init() {}

    /// A finished sticker with the default style (white 8 pt smooth border, plain finish).
    public func cutout(from image: UIImage, options: Options = .init()) async throws -> StickerCutout {
        let source = try await source(from: image, options: options)
        guard let sticker = StickerStyler.render(source, style: StickerStyle(), canvas: options.canvasSize) else {
            throw CutoutError.renderFailed
        }
        return StickerCutout(image: sticker, kind: source.kind, subjectCount: source.subjectCount)
    }

    /// Only the lifted subject (no border, no finish), for the editing zone to style with `StickerStyler`.
    /// This is the slow, Vision step; run it once per photo or per cutout/shape choice.
    public func source(from image: UIImage, options: Options = .init()) async throws -> StickerSource {
        guard let cg = image.cgImage else { throw CutoutError.unreadableImage }
        let orientation = image.imageOrientation.cgOrientation
        return try await Task.detached(priority: .userInitiated) {
            try CutoutPipeline(cgImage: cg, orientation: orientation, options: options).run()
        }.value
    }
}

// MARK: - Pipeline

struct CutoutPipeline {
    nonisolated(unsafe) static let context = CIContext(options: [.cacheIntermediates: false])

    let source: CIImage
    let handler: VNImageRequestHandler
    let options: StickerCutoutService.Options

    init(cgImage: CGImage, orientation: CGImagePropertyOrientation, options: StickerCutoutService.Options) {
        let oriented = CIImage(cgImage: cgImage).oriented(orientation)
        source = oriented.transformed(by: CGAffineTransform(translationX: -oriented.extent.minX, y: -oriented.extent.minY))
        handler = VNImageRequestHandler(cgImage: cgImage, orientation: orientation)
        self.options = options
    }

    func run() throws -> StickerSource {
        switch options.mode {
        case .shape(let style):
            return try shapeSticker(style)
        case .document:
            return try documentSticker() ?? shapeSticker(options.fallbackShape)
        case .person:
            if let matte = personMatte() {
                return try lift(mask: clean(matte), kind: .person, subjectCount: 1)
            }
            return try shapeSticker(options.fallbackShape)
        case .auto, .subject:
            if let sticker = try? subjectSticker() { return sticker }
            if options.mode == .auto, let paper = try documentSticker() { return paper }
            return try shapeSticker(options.fallbackShape)
        }
    }

    // MARK: Subject (Vision foreground instances)

    private func subjectSticker() throws -> StickerSource? {
        let request = VNGenerateForegroundInstanceMaskRequest()
        try handler.perform([request])
        guard let observation = request.results?.first, !observation.allInstances.isEmpty else { return nil }

        let map = Self.bytes(of: observation.instanceMask)
        let stats = CutoutGeometry.labelStats(bytes: map.bytes, width: map.width, height: map.height, bytesPerRow: map.bytesPerRow)
        var label = CutoutGeometry.largestLabel(stats)
        if let tap = options.tapPoint {
            let hit = CutoutGeometry.label(atNormalized: tap, bytes: map.bytes, width: map.width, height: map.height, bytesPerRow: map.bytesPerRow)
            if hit != 0, observation.allInstances.contains(Int(hit)) { label = hit }
        }
        guard let label, let chosen = stats[label] else { return nil }
        let bounds = chosen.normalizedBounds(width: map.width, height: map.height)

        let scaled = try observation.generateScaledMaskForImage(forInstances: IndexSet(integer: Int(label)), from: handler)
        var mask = fit(CIImage(cvPixelBuffer: scaled))
        var kind = StickerCutout.Kind.subject
        if options.mode == .auto, isMostlyPerson(bounds), let person = personMatte() {
            // Keep only this person: the fine person matte, limited to a slightly grown instance mask.
            let grown = mask.applyingFilter("CIMorphologyMaximum", parameters: [kCIInputRadiusKey: max(4, source.extent.width / 120)])
            mask = person.applyingFilter("CIMultiplyCompositing", parameters: [kCIInputBackgroundImageKey: grown]).cropped(to: source.extent)
            kind = .person
        }
        return try lift(mask: clean(mask), kind: kind, subjectCount: stats.count)
    }

    /// True when a detected human covers most of the chosen subject's bounds (top-left normalized).
    private func isMostlyPerson(_ subject: CGRect) -> Bool {
        let request = VNDetectHumanRectanglesRequest()
        request.upperBodyOnly = false
        guard (try? handler.perform([request])) != nil, let humans = request.results else { return false }
        let area = subject.width * subject.height
        guard area > 0 else { return false }
        return humans.contains { human in
            let b = human.boundingBox
            let topLeft = CGRect(x: b.minX, y: 1 - b.maxY, width: b.width, height: b.height)
            let overlap = topLeft.intersection(subject)
            return !overlap.isNull && overlap.width * overlap.height / area > 0.5
        }
    }

    private func personMatte() -> CIImage? {
        let request = VNGeneratePersonSegmentationRequest()
        request.qualityLevel = .accurate
        request.outputPixelFormat = kCVPixelFormatType_OneComponent8
        guard (try? handler.perform([request])) != nil, let buffer = request.results?.first?.pixelBuffer else { return nil }
        return fit(CIImage(cvPixelBuffer: buffer))
    }

    // MARK: Document (flat paper)

    private func documentSticker() throws -> StickerSource? {
        let request = VNDetectDocumentSegmentationRequest()
        guard (try? handler.perform([request])) != nil,
              let doc = request.results?.first, doc.confidence >= 0.6 else { return nil }
        let size = source.extent.size
        func point(_ p: CGPoint) -> CIVector { CIVector(cgPoint: CGPoint(x: p.x * size.width, y: p.y * size.height)) }
        let straight = source.applyingFilter("CIPerspectiveCorrection", parameters: [
            "inputTopLeft": point(doc.topLeft), "inputTopRight": point(doc.topRight),
            "inputBottomLeft": point(doc.bottomLeft), "inputBottomRight": point(doc.bottomRight),
        ])
        guard straight.extent.width > 1, straight.extent.height > 1,
              let cg = Self.context.createCGImage(straight, from: straight.extent) else { return nil }
        let aspect = CGFloat(cg.width) / CGFloat(cg.height)
        return StickerSource(image: try Self.framedSource(cg, aspect: aspect) { CutoutGeometry.paperPath(in: $0) },
                             kind: .document, subjectCount: 0)
    }

    // MARK: Shape fallback

    private func shapeSticker(_ style: StickerShapeStyle) throws -> StickerSource {
        let e = source.extent
        let side = min(e.width, e.height)
        let square = CGRect(x: e.midX - side / 2, y: e.midY - side / 2, width: side, height: side)
        guard let cg = Self.context.createCGImage(source, from: square) else { throw StickerCutoutService.CutoutError.renderFailed }
        return StickerSource(image: try Self.framedSource(cg, aspect: 1) { CutoutGeometry.shapePath(style, in: $0) },
                             kind: .shape(style), subjectCount: 0)
    }

    /// The photo clipped to a shape with no white edge, cropped to the shape: the styler adds the border.
    static func framedSource(_ photo: CGImage, aspect: CGFloat, path: (CGRect) -> CGPath) throws -> CGImage {
        let canvas: CGFloat = 1024
        let framed = renderFramed(photo, canvas: canvas, aspect: aspect, edge: false, path: path)
        let outer = CutoutGeometry.stickerRect(canvas: canvas, aspect: aspect).integral
        guard let cg = framed.cgImage?.cropping(to: outer) else { throw StickerCutoutService.CutoutError.renderFailed }
        return cg
    }

    /// White die-cut shape with the photo clipped inside it, on the sticker grid. Uses Core Graphics (top-left origin).
    static func renderFramed(_ photo: CGImage, canvas: CGFloat, aspect: CGFloat, edge hasEdge: Bool = true,
                             path: (CGRect) -> CGPath) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = false
        let outer = CutoutGeometry.stickerRect(canvas: canvas, aspect: aspect)
        let edge = hasEdge ? min(outer.width, outer.height) * CutoutGeometry.edgeFraction : 0
        let inner = outer.insetBy(dx: edge, dy: edge)
        return UIGraphicsImageRenderer(size: CGSize(width: canvas, height: canvas), format: format).image { ctx in
            let cg = ctx.cgContext
            cg.addPath(path(outer))
            cg.setFillColor(UIColor.white.cgColor)
            cg.fillPath()
            cg.addPath(path(inner))
            cg.clip()
            let photoSize = CGSize(width: photo.width, height: photo.height)
            let fill = max(inner.width / photoSize.width, inner.height / photoSize.height)
            let drawn = CGSize(width: photoSize.width * fill, height: photoSize.height * fill)
            UIImage(cgImage: photo).draw(in: CGRect(x: inner.midX - drawn.width / 2, y: inner.midY - drawn.height / 2,
                                                    width: drawn.width, height: drawn.height))
        }
    }

    // MARK: Matte + die-cut (Core Image, bottom-left origin)

    /// Scales a mask of any resolution onto the source extent.
    private func fit(_ mask: CIImage) -> CIImage {
        let sx = source.extent.width / mask.extent.width, sy = source.extent.height / mask.extent.height
        return mask.transformed(by: CGAffineTransform(scaleX: sx, y: sy)).cropped(to: source.extent)
    }

    /// Closes pinholes and gives the matte a soft 1 px edge.
    private func clean(_ mask: CIImage) -> CIImage {
        let r = max(1, min(source.extent.width, source.extent.height) / 400)
        return mask
            .applyingFilter("CIMorphologyMaximum", parameters: [kCIInputRadiusKey: r])
            .applyingFilter("CIMorphologyMinimum", parameters: [kCIInputRadiusKey: r])
            .applyingFilter("CIGaussianBlur", parameters: [kCIInputRadiusKey: 0.8])
            .cropped(to: source.extent)
    }

    /// The subject on a transparent background, cropped to the matte (plus a small margin).
    private func lift(mask: CIImage, kind: StickerCutout.Kind, subjectCount: Int) throws -> StickerSource {
        let e = source.extent
        let clear = CIImage(color: .clear).cropped(to: e)
        let fullMask = mask.composited(over: CIImage(color: .black).cropped(to: e)).cropped(to: e)
        let subject = source.applyingFilter("CIBlendWithMask", parameters: [
            kCIInputBackgroundImageKey: clear, kCIInputMaskImageKey: fullMask,
        ]).cropped(to: e)
        guard let cover = Self.coverage(of: fullMask, in: e), cover.bounds.width > 0, cover.bounds.height > 0 else {
            throw StickerCutoutService.CutoutError.renderFailed
        }
        let crop = CGRect(x: e.minX + cover.bounds.minX * e.width, y: e.maxY - cover.bounds.maxY * e.height,
                          width: cover.bounds.width * e.width, height: cover.bounds.height * e.height)
            .insetBy(dx: -4, dy: -4).intersection(e).integral
        // Keep sources a sensible size: the styler re-renders them on every edit.
        let longest = max(crop.width, crop.height)
        let k = min(1, 1400 / longest)
        let out = subject.cropped(to: crop)
            .transformed(by: CGAffineTransform(translationX: -crop.minX, y: -crop.minY))
            .transformed(by: CGAffineTransform(scaleX: k, y: k))
        let rect = CGRect(x: 0, y: 0, width: (crop.width * k).rounded(), height: (crop.height * k).rounded())
        guard let cg = Self.context.createCGImage(out, from: rect, format: .RGBA8,
                                                  colorSpace: CGColorSpace(name: CGColorSpace.sRGB)) else {
            throw StickerCutoutService.CutoutError.renderFailed
        }
        return StickerSource(image: cg, kind: kind, subjectCount: subjectCount)
    }

    /// Fits a bordered sticker into the 220 / 280 box of an S × S canvas, centred on its main mass.
    static func placeOnGrid(_ sticker: CIImage, coverageMask: CIImage, in canvasRect: CGRect, canvas S: CGFloat) -> CIImage? {
        guard let cover = coverage(of: coverageMask, in: canvasRect), cover.bounds.width > 0, cover.bounds.height > 0 else { return nil }
        // Content rect in Core Image coordinates (bottom-left origin).
        let content = CGRect(x: canvasRect.minX + cover.bounds.minX * canvasRect.width,
                             y: canvasRect.maxY - cover.bounds.maxY * canvasRect.height,
                             width: cover.bounds.width * canvasRect.width,
                             height: cover.bounds.height * canvasRect.height)
        let centroid = CGPoint(x: (cover.centroid.x - cover.bounds.minX) / cover.bounds.width,
                               y: (cover.centroid.y - cover.bounds.minY) / cover.bounds.height)
        let place = CutoutGeometry.gridPlacement(contentSize: content.size, centroid: centroid, canvas: S)
        let scale = place.width / content.width
        let placed = sticker.cropped(to: content)
            .transformed(by: CGAffineTransform(translationX: -content.minX, y: -content.minY))
            .transformed(by: CGAffineTransform(scaleX: scale, y: scale))
            .transformed(by: CGAffineTransform(translationX: place.minX, y: S - place.maxY))
        return placed.composited(over: CIImage(color: .clear)).cropped(to: CGRect(x: 0, y: 0, width: S, height: S))
    }

    /// Bounds and centre of mass of a grayscale mask, measured on a small top-left-origin bitmap.
    static func coverage(of mask: CIImage, in rect: CGRect) -> (bounds: CGRect, centroid: CGPoint)? {
        let side: CGFloat = 256
        let s = side / max(rect.width, rect.height)
        let w = max(1, Int(rect.width * s)), h = max(1, Int(rect.height * s))
        let small = mask.transformed(by: CGAffineTransform(translationX: -rect.minX, y: -rect.minY))
            .transformed(by: CGAffineTransform(scaleX: CGFloat(w) / rect.width, y: CGFloat(h) / rect.height))
        guard let cg = context.createCGImage(small, from: CGRect(x: 0, y: 0, width: w, height: h)) else { return nil }
        var bytes = [UInt8](repeating: 0, count: w * h)
        let drew = bytes.withUnsafeMutableBytes { buffer -> Bool in
            guard let ctx = CGContext(data: buffer.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w,
                                      space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue) else { return false }
            ctx.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
            return true
        }
        guard drew else { return nil }
        return CutoutGeometry.coverage(bytes: bytes, width: w, height: h, bytesPerRow: w)
    }

    /// Copies an 8-bit single-channel pixel buffer into an array (row 0 = top).
    static func bytes(of buffer: CVPixelBuffer) -> (bytes: [UInt8], width: Int, height: Int, bytesPerRow: Int) {
        CVPixelBufferLockBaseAddress(buffer, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(buffer, .readOnly) }
        let w = CVPixelBufferGetWidth(buffer), h = CVPixelBufferGetHeight(buffer), bpr = CVPixelBufferGetBytesPerRow(buffer)
        guard let base = CVPixelBufferGetBaseAddress(buffer) else { return ([], 0, 0, 0) }
        let data = Array(UnsafeBufferPointer(start: base.assumingMemoryBound(to: UInt8.self), count: bpr * h))
        return (data, w, h, bpr)
    }
}

extension UIImage.Orientation {
    var cgOrientation: CGImagePropertyOrientation {
        switch self {
        case .up: .up
        case .down: .down
        case .left: .left
        case .right: .right
        case .upMirrored: .upMirrored
        case .downMirrored: .downMirrored
        case .leftMirrored: .leftMirrored
        case .rightMirrored: .rightMirrored
        @unknown default: .up
        }
    }
}
