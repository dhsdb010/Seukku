import CoreGraphics
import Testing
import UIKit
@testable import SeukkuKit

@Suite struct StickerStyleTests {
    /// A red disc on a transparent square: a stand-in for a lifted subject.
    func disc(_ side: Int = 400) -> CGImage {
        let ctx = CGContext(data: nil, width: side, height: side, bitsPerComponent: 8, bytesPerRow: 0,
                            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.setFillColor(UIColor.red.cgColor)
        ctx.fillEllipse(in: CGRect(x: 0, y: 0, width: side, height: side))
        return ctx.makeImage()!
    }

    func pixel(_ image: UIImage, _ x: Int, _ y: Int) -> (r: UInt8, g: UInt8, b: UInt8, a: UInt8) {
        var px = [UInt8](repeating: 0, count: 4)
        let ctx = CGContext(data: &px, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
                            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        let cg = image.cgImage!
        ctx.draw(cg, in: CGRect(x: -x, y: -(cg.height - 1 - y), width: cg.width, height: cg.height))
        return (px[0], px[1], px[2], px[3])
    }

    @Test func borderPixelsFollowTheGrid() {
        // 8 pt on the 220 box for a 204 px subject → 8 px, so subject + 2 borders = 220.
        #expect(abs(StickerStyle().borderPixels(forSubjectSide: 204) - 8) < 0.01)
        #expect(StickerStyle(borderWidth: 0).borderPixels(forSubjectSide: 204) == 0)
    }

    @Test func defaultStyleSitsOnTheGridWithAWhiteEdge() throws {
        let image = try #require(StickerStyler.render(disc(), style: StickerStyle(), canvas: 280))
        #expect(image.size == CGSize(width: 280, height: 280))
        #expect(pixel(image, 2, 2).a == 0)                    // outside the 220 box
        let centre = pixel(image, 140, 140)
        #expect(centre.r > 200 && centre.g < 60)               // the red subject
        let edge = pixel(image, 140, 34)                       // just inside the 220 box top: the white border
        #expect(edge.a == 255 && edge.g > 200 && edge.b > 200)
    }

    @Test func noBorderLeavesTheSubjectEdge() throws {
        let image = try #require(StickerStyler.render(disc(), style: StickerStyle(borderWidth: 0), canvas: 280))
        let top = pixel(image, 140, 33)                         // the subject now fills the box itself
        #expect(top.r > 200 && top.g < 80)
    }

    @Test func borderColourIsUsed() throws {
        let image = try #require(StickerStyler.render(disc(), style: StickerStyle(borderWidth: 12, borderColor: "0050EA"), canvas: 280))
        let edge = pixel(image, 140, 34)
        #expect(edge.b > 180 && edge.r < 40)
    }

    @Test func monoIsGrey() throws {
        let image = try #require(StickerStyler.render(disc(), style: StickerStyle(finish: .mono), canvas: 280))
        let c = pixel(image, 140, 140)
        #expect(abs(Int(c.r) - Int(c.g)) < 8 && abs(Int(c.g) - Int(c.b)) < 8)
    }

    @Test func wordsShrinkTheStickerAndSitInTheBox() throws {
        let plain = try #require(StickerStyler.render(disc(), style: StickerStyle(), canvas: 280))
        let worded = try #require(StickerStyler.render(disc(), style: StickerStyle(text: "my mug"), canvas: 280))
        #expect(pixel(plain, 140, 31).a == 255)
        #expect(pixel(worded, 140, 31).a == 0)                  // sticker shrank to make room
        #expect(pixel(worded, 140, 240).a == 255)               // the white word pill near the bottom of the box
        #expect(pixel(worded, 2, 278).a == 0)
    }

    @Test func holoFinishesAreFlagged() {
        #expect(StickerFinish.allCases.filter(\.isHolo) == [.glitterEdge, .holoFilm, .foilRim])
    }
}
