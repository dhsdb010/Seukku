import CoreGraphics
import Testing
import UIKit
@testable import SeukkuKit

@Suite struct CutoutRenderTests {
    /// A solid red photo, so any pixel inside the shape should be red and the canvas corners clear.
    func redPhoto(_ w: Int, _ h: Int) -> CGImage {
        let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0,
                            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.setFillColor(UIColor.red.cgColor)
        ctx.fill(CGRect(x: 0, y: 0, width: w, height: h))
        return ctx.makeImage()!
    }

    func pixel(_ image: UIImage, _ x: Int, _ y: Int) -> (r: UInt8, a: UInt8) {
        var px = [UInt8](repeating: 0, count: 4)
        let ctx = CGContext(data: &px, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
                            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        let cg = image.cgImage!
        ctx.draw(cg, in: CGRect(x: -x, y: -(cg.height - 1 - y), width: cg.width, height: cg.height))
        return (px[0], px[3])
    }

    @Test(arguments: StickerShapeStyle.allCases)
    func shapeStickerSitsOnTheGrid(style: StickerShapeStyle) {
        let image = CutoutPipeline.renderFramed(redPhoto(300, 200), canvas: 280, aspect: 1) {
            CutoutGeometry.shapePath(style, in: $0)
        }
        #expect(image.size == CGSize(width: 280, height: 280))
        #expect(pixel(image, 2, 2).a == 0)            // outside the 220 box: transparent
        let centre = pixel(image, 140, 140)
        #expect(centre.a == 255 && centre.r > 200)    // photo fills the middle
    }

    @Test func paperKeepsItsAspect() {
        let image = CutoutPipeline.renderFramed(redPhoto(400, 200), canvas: 280, aspect: 2) { CutoutGeometry.paperPath(in: $0) }
        #expect(pixel(image, 140, 60).a == 0)          // above the 110-tall paper strip
        #expect(pixel(image, 140, 140).a == 255)
    }

    /// End to end: whatever Vision finds (the Simulator is unreliable), the service always hands back a sticker.
    @Test func cutoutAlwaysReturnsAGridSticker() async throws {
        let size = CGSize(width: 600, height: 800)
        let photo = UIGraphicsImageRenderer(size: size).image { ctx in
            UIColor(white: 0.92, alpha: 1).setFill(); ctx.fill(CGRect(origin: .zero, size: size))
            UIColor.systemBlue.setFill(); ctx.cgContext.fillEllipse(in: CGRect(x: 180, y: 260, width: 240, height: 240))
        }
        let result = try await StickerCutoutService().cutout(from: photo, options: .init(canvasSize: 512))
        #expect(result.image.size == CGSize(width: 512, height: 512))
        #expect(pixel(result.image, 1, 1).a == 0)
        let forced = try await StickerCutoutService().cutout(from: photo, options: .init(mode: .shape(.ticket), canvasSize: 512))
        #expect(forced.kind == .shape(.ticket))
    }
}
