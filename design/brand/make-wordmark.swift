import AppKit
import CoreText
var err: Unmanaged<CFError>?
CTFontManagerRegisterFontsForURL(URL(fileURLWithPath: CommandLine.arguments[1]) as CFURL, .process, &err)
let W = 2900, H = 1400
let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: W, pixelsHigh: H, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
NSColor.clear.setFill(); NSRect(x: 0, y: 0, width: W, height: H).fill()
let blue = NSColor(red: 0, green: 0.31, blue: 0.92, alpha: 1), pink = NSColor(red: 1, green: 0, blue: 0.6, alpha: 1)
let font = NSFont(name: "SeukkuHand-Regular", size: 640)!
let word = NSMutableAttributedString(string: "Seukku", attributes: [.font: font, .foregroundColor: blue, .kern: -18,
    .strokeColor: blue, .strokeWidth: -7])   // negative stroke = fill + heavier felt-pen weight
let size = word.size()
word.draw(at: NSPoint(x: (CGFloat(W) - size.width) / 2 + 120, y: 330))
let star = NSAttributedString(string: "★", attributes: [.font: NSFont(name: "SeukkuHand-Regular", size: 420)!, .foregroundColor: pink, .strokeColor: pink, .strokeWidth: -6])
star.draw(at: NSPoint(x: (CGFloat(W) - size.width) / 2 - 230, y: 760))
// smile underline like a sticker swoosh
let path = NSBezierPath(); path.lineWidth = 70; path.lineCapStyle = .round
path.move(to: NSPoint(x: 900, y: 300)); path.curve(to: NSPoint(x: 2190, y: 330), controlPoint1: NSPoint(x: 1240, y: 90), controlPoint2: NSPoint(x: 1840, y: 90))
pink.setStroke(); path.stroke()
NSGraphicsContext.restoreGraphicsState()
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: CommandLine.arguments[2]))
