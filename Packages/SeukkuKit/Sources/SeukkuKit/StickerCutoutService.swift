import CoreImage
import CoreImage.CIFilterBuiltins
import UIKit
import Vision

/// Turns a photo into a die-cut sticker entirely on-device:
/// Vision foreground mask → crop to the subject → white outline (dilated alpha) → PNG.
/// Note: `VNGenerateForegroundInstanceMaskRequest` is unreliable in the Simulator; test on a device.
public struct StickerCutoutService: Sendable {
    public enum CutoutError: Error, Equatable {
        case noSubjectFound
        case renderFailed
    }

    public init() {}

    public func makeSticker(from image: UIImage, outlineWidth: CGFloat = 14) async throws -> UIImage {
        guard let cg = image.cgImage else { throw CutoutError.renderFailed }
        let orientation = image.imageOrientation.cgOrientation
        return try await Task.detached(priority: .userInitiated) {
            let handler = VNImageRequestHandler(cgImage: cg, orientation: orientation)
            let request = VNGenerateForegroundInstanceMaskRequest()
            try handler.perform([request])
            guard let observation = request.results?.first, !observation.allInstances.isEmpty else {
                throw CutoutError.noSubjectFound
            }
            let masked = try observation.generateMaskedImage(ofInstances: observation.allInstances, from: handler, croppedToInstancesExtent: true)
            return try Self.addOutline(to: CIImage(cvPixelBuffer: masked), width: outlineWidth)
        }.value
    }

    /// Dilates the alpha channel, fills it white, and composites the cutout on top.
    static func addOutline(to subject: CIImage, width: CGFloat) throws -> UIImage {
        let padded = subject.transformed(by: CGAffineTransform(translationX: width * 2, y: width * 2))
        let canvas = CGRect(x: 0, y: 0, width: subject.extent.width + width * 4, height: subject.extent.height + width * 4)

        let alpha = CIFilter.colorMatrix()
        alpha.inputImage = padded
        alpha.rVector = CIVector(x: 0, y: 0, z: 0, w: 1)
        alpha.gVector = CIVector(x: 0, y: 0, z: 0, w: 1)
        alpha.bVector = CIVector(x: 0, y: 0, z: 0, w: 1)
        alpha.aVector = CIVector(x: 0, y: 0, z: 0, w: 1)

        let dilate = CIFilter.morphologyMaximum()
        dilate.inputImage = alpha.outputImage
        dilate.radius = Float(width)

        guard let outline = dilate.outputImage?.cropped(to: canvas) else { throw CutoutError.renderFailed }
        let composed = padded.composited(over: outline)
        let context = CIContext()
        guard let out = context.createCGImage(composed, from: canvas) else { throw CutoutError.renderFailed }
        return UIImage(cgImage: out)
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
