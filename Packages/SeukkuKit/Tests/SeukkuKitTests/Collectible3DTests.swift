import SceneKit
import Testing
@testable import SeukkuKit

@Suite struct Collectible3DTests {
    /// The knight renders to a transparent sticker image with something drawn in the middle.
    @MainActor @Test func rendersAStickerImage() throws {
        let image = try #require(Collectible3D.knight.render(finish: .matteBlack, size: CGSize(width: 64, height: 64)))
        #expect(image.size == CGSize(width: 64, height: 64))
        let cg = try #require(image.cgImage)
        let ctx = try #require(CGContext(data: nil, width: 64, height: 64, bitsPerComponent: 8, bytesPerRow: 256,
                                         space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        ctx.draw(cg, in: CGRect(x: 0, y: 0, width: 64, height: 64))
        let px = try #require(ctx.data?.assumingMemoryBound(to: UInt8.self))
        let alpha = { (x: Int, y: Int) in px[(y * 64 + x) * 4 + 3] }
        #expect(alpha(0, 0) == 0)          // transparent corner
        #expect(alpha(32, 32) > 200)       // the knight in the middle
    }
}
