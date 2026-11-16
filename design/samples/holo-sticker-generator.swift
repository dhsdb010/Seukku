// Holographic die-cut sticker generator v4 (on-device: Vision + Core Image + CoreGraphics).
// Default look (refs: Figma / Canva / iFood holo stickers): silver holographic body washed with pastel rainbow,
// art kept in its own colours as printed foil, a rolled corner, on charcoal.
// --premium (luxury product-shot brief): crisp white die-cut rim, 5-colour foil (cyan, emerald, gold, magenta,
// purple), slightly raised ink, micro-scratches, visible vinyl thickness, matte adhesive backing on the curl,
// deep matte black studio background with a softbox from the upper-left and a rim light on the right.
// usage: holo <input> <out.jpg> <preview.png> [--size=4096] [--angle=deg] [--foil=0.45] [--border=0.03]
//             [--peel=0.075] [--fill=1.0] [--alpha] [--silver-white] [--premium] [--hologram]
//   --hologram      (with --premium) diffraction-grating rainbow lines + a pressed star-flower motif
//   --alpha         use the input PNG's transparency (logos) instead of Vision subject lifting
//   --fill          die-cut smoothing: 0.5 hugs the art, 2+ makes a rounder blob
//   --silver-white  white parts of a logo become silver foil
// samples: dog      holo dog.webp out.jpg out.png --fill=1.0 --border=0.03 --peel=0.045 --foil=0.45 --angle=50
//          logo     holo wordmark.png out.jpg out.png --alpha --fill=0.6 --border=0.03 --peel=0.085 --foil=0.6 --angle=40
//          premium  holo wordmark.png out.jpg out.png --alpha --premium --fill=0.6 --border=0.032 --peel=0.085 --foil=0.6 --angle=40
//          hologram add --hologram to the premium line
import AppKit
import CoreImage
import CoreImage.CIFilterBuiltins
import ImageIO
import Vision

var opt: [String: String] = [:], pos: [String] = []
for a in CommandLine.arguments.dropFirst() {
    if a.hasPrefix("--") { let kv = a.dropFirst(2).split(separator: "=", maxSplits: 1).map(String.init); opt[kv[0]] = kv.count > 1 ? kv[1] : "1" }
    else { pos.append(a) }
}
let N = Int(opt["size"] ?? "4096")!
let forcedAngle = opt["angle"].map { Float($0)! }
let foil = Float(opt["foil"] ?? "0.45")!
let usesAlpha = opt["alpha"] != nil          // logo/PNG input: use its own transparency instead of Vision
let silverWhite = opt["silver-white"] != nil // white parts of a logo become silver holo (like printed foil)
let fill = Float(opt["fill"] ?? "1.0")!
let premium = opt["premium"] != nil
let hologram = opt["hologram"] != nil       // diffraction-grating rainbow + pressed star motif (security-hologram look)         // v4: white rim, 5-colour foil, raised ink, scratches, matte backing, studio light      // die-cut closing strength (higher = smoother, fuller outline)
let ci = CIContext(options: [.workingColorSpace: CGColorSpace(name: CGColorSpace.sRGB)!])
let rgb = CGColorSpace(name: CGColorSpace.sRGB)!
let Nf = Float(N)

// ---------- lift subject ----------
let src = CGImageSourceCreateWithURL(URL(fileURLWithPath: pos[0]) as CFURL, nil)!
let photo = CGImageSourceCreateImageAtIndex(src, 0, nil)!
func liftSubject(_ img: CGImage) throws -> CGImage {
    let handler = VNImageRequestHandler(cgImage: img)
    let req = VNGenerateForegroundInstanceMaskRequest()
    try handler.perform([req])
    guard let obs = req.results?.first else { fatalError("no subject") }
    let buf = try obs.generateMaskedImage(ofInstances: obs.allInstances, from: handler, croppedToInstancesExtent: true)
    let c = CIImage(cvPixelBuffer: buf)
    return ci.createCGImage(c, from: c.extent)!
}
/// Crop a transparent PNG to its visible pixels so the art is centred.
func trimmed(_ img: CGImage) -> CGImage {
    let w = img.width, h = img.height
    var buf = [UInt8](repeating: 0, count: w * h * 4)
    let ctx = CGContext(data: &buf, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: rgb,
                        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    ctx.draw(img, in: CGRect(x: 0, y: 0, width: w, height: h))
    var x0 = w, y0 = h, x1 = 0, y1 = 0
    for y in 0..<h { for x in 0..<w where buf[(y * w + x) * 4 + 3] > 8 { x0 = min(x0, x); x1 = max(x1, x); y0 = min(y0, y); y1 = max(y1, y) } }
    return x1 > x0 ? img.cropping(to: CGRect(x: x0, y: y0, width: x1 - x0 + 1, height: y1 - y0 + 1))! : img
}
let cut = usesAlpha ? trimmed(photo) : try liftSubject(photo)

// ---------- buffer helpers (row 0 = top) ----------
func drawRGBA(_ img: CGImage, in rect: CGRect) -> [UInt8] {
    var buf = [UInt8](repeating: 0, count: N * N * 4)
    let ctx = CGContext(data: &buf, width: N, height: N, bitsPerComponent: 8, bytesPerRow: N * 4, space: rgb,
                        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    ctx.interpolationQuality = .high
    ctx.draw(img, in: rect)
    return buf
}
func toCI(_ a: [Float]) -> CIImage {
    var f = a
    return CIImage(bitmapData: Data(bytes: &f, count: f.count * 4), bytesPerRow: N * 4,
                   size: CGSize(width: N, height: N), format: .Rf, colorSpace: nil)
}
func fromCI(_ img: CIImage) -> [Float] {   // float throughout: no 8-bit contour banding in bevels
    var out = [Float](repeating: 0, count: N * N)
    ci.render(img, toBitmap: &out, rowBytes: N * 4, bounds: CGRect(x: 0, y: 0, width: N, height: N), format: .Rf, colorSpace: nil)
    return out
}
func blur(_ a: [Float], _ sigma: Float) -> [Float] {
    let f = CIFilter.gaussianBlur(); f.inputImage = toCI(a).clampedToExtent(); f.radius = sigma
    return fromCI(f.outputImage!.cropped(to: CGRect(x: 0, y: 0, width: N, height: N)))
}
/// Morphology at 1/4 resolution (fast), then smoothed back to full size.
func morph(_ a: [Float], radius: Float, grow: Bool) -> [Float] {
    let small = toCI(a).transformed(by: CGAffineTransform(scaleX: 0.25, y: 0.25))
    let img: CIImage
    if grow { let f = CIFilter.morphologyMaximum(); f.inputImage = small; f.radius = radius / 4; img = f.outputImage! }
    else { let f = CIFilter.morphologyMinimum(); f.inputImage = small.clampedToExtent(); f.radius = radius / 4; img = f.outputImage! }
    return fromCI(img.transformed(by: CGAffineTransform(scaleX: 4, y: 4)).cropped(to: CGRect(x: 0, y: 0, width: N, height: N)))
}
func threshold(_ a: [Float], _ at: Float = 0.5, _ sharp: Float = 12) -> [Float] {
    a.map { min(1, max(0, ($0 - at) * sharp + 0.5)) }
}
func at(_ a: [Float], _ x: Int, _ y: Int) -> Float { a[min(N - 1, max(0, y)) * N + min(N - 1, max(0, x))] }

// ---------- place the art: ~74% of the canvas ----------
let scale = min(CGFloat(N) * 0.74 / CGFloat(cut.height), CGFloat(N) * 0.78 / CGFloat(cut.width))
let w = CGFloat(cut.width) * scale, h = CGFloat(cut.height) * scale
let photoBuf = drawRGBA(cut, in: CGRect(x: (CGFloat(N) - w) / 2, y: (CGFloat(N) - h) / 2, width: w, height: h))
// defringe: tighten the Vision matte a little so no grey halo shows on the foil
let rawA = (0..<N * N).map { Float(photoBuf[$0 * 4 + 3]) / 255 }
let A = threshold(blur(rawA, Nf / 1400), 0.86, 8)

// ---------- die-cut: closing (fills gaps between legs/ears) then an even border ----------
let b = Nf * Float(opt["border"] ?? "0.03")!                               // border width
var O = morph(A, radius: b * (1 + fill), grow: true)
O = threshold(blur(O, b * 0.8 * fill))
O = morph(O, radius: b * fill, grow: false)       // net offset ≈ 1 border, rounded concave corners
O = threshold(blur(O, b * 0.35), 0.5, 10)
O = zip(O, morph(A, radius: b * 0.8, grow: true)).map { max($0, $1) }   // never thinner than ~0.8 b
O = threshold(blur(O, b * 0.25), 0.5, 10)

// surface normal of the die-cut edge (for chrome lighting + bevel)
let Os = blur(O, b * 0.55)
let As = blur(A, b * 0.12)

// ---------- peel: roll the upper-right corner onto a cylinder ----------
// Paper beyond the crease (s > t) is lifted and rolled back over the sticker:
//   u ∈ [0, πr]     → on the cylinder: s = t + r·sinθ, height r(1−cosθ), θ = u/r
//   u ∈ (πr, L]     → flat on top, back side up: s = t − (u − πr)
struct Peel { var angle: Float; var t: Float; var L: Float; var r: Float; var score: Float }
let stepS = max(1, N / 400)
func peelCandidate(_ deg: Float) -> Peel? {
    let a = deg * .pi / 180, dx = cos(a), dy = -sin(a)
    var smax: Float = -.infinity
    for y in Swift.stride(from: 0, to: N, by: stepS) { for x in Swift.stride(from: 0, to: N, by: stepS) where O[y * N + x] > 0.5 {
        smax = max(smax, Float(x) * dx + Float(y) * dy) } }
    let L = Nf * Float(opt["peel"] ?? "0.075")!, r = L * 0.20
    let t = smax - L
    // covered + lifted area: s ∈ [t − (L − πr), smax]; penalize covering the photo, reward a short crease
    var photo: Float = 0, area: Float = 0, pmin: Float = .infinity, pmax: Float = -.infinity
    for y in Swift.stride(from: 0, to: N, by: stepS) { for x in Swift.stride(from: 0, to: N, by: stepS) {
        let i = y * N + x; guard O[i] > 0.5 else { continue }
        let s = Float(x) * dx + Float(y) * dy
        if s > t - (L - .pi * r) { area += 1; if A[i] > 0.5 { photo += 1 } }
        if abs(s - t) < Float(stepS) { let p = -Float(x) * dy + Float(y) * dx; pmin = min(pmin, p); pmax = max(pmax, p) }
    } }
    guard area > 0, pmax > pmin else { return nil }
    let score = photo / area * 3 + (pmax - pmin) / L * 0.5 + abs(deg - 45) / 90
    print("  cand", deg, "photo", photo / area, "crease/L", (pmax - pmin) / L, "score", score)
    return Peel(angle: deg, t: t, L: L, r: r, score: score)
}
let angles: [Float] = forcedAngle.map { [$0] } ?? Array(Swift.stride(from: Float(20), through: 70, by: 5))
guard let peel = angles.compactMap(peelCandidate).min(by: { $0.score < $1.score }) else { fatalError("no corner") }
print("peel", peel.angle, "score", peel.score)
let pa = peel.angle * .pi / 180, pdx = cos(pa), pdy = -sin(pa)
let pt = peel.t, pL = peel.L, pr = peel.r
func sOf(_ x: Float, _ y: Float) -> Float { x * pdx + y * pdy }

// ---------- materials ----------
func hsv(_ h: Float, _ s: Float, _ v: Float) -> SIMD3<Float> {
    let hh = (h - floor(h)) * 6, i = Int(hh), f = hh - Float(i)
    let p = v * (1 - s), q = v * (1 - s * f), u = v * (1 - s * (1 - f))
    switch i % 6 { case 0: return [v, u, p]; case 1: return [q, v, p]; case 2: return [p, v, u]
                   case 3: return [p, q, v]; case 4: return [u, p, v]; default: return [v, p, q] }
}
/// Holographic hue field: large smooth swirls (like the foil in the reference) + fine diffraction ripple.
func holoHue(_ u: Float, _ v: Float) -> Float {
    0.92 + u * 1.15 - v * 0.75 + 0.22 * sin(u * 6.1 + v * 4.3) + 0.12 * cos(v * 9.7 - u * 3.1)
}
/// Anisotropic light streaks across the foil.
func streak(_ u: Float, _ v: Float) -> Float {
    let d = u * 0.8 + v * 0.6
    return pow(max(0, sin(d * 9.0 + 1.2)), 6) * 0.8 + pow(max(0, sin(d * 23 - 0.7)), 14) * 0.5
}
/// Chrome-holo border colour at (u,v) whose edge normal is n (unit, image coords).
/// Silver foil base with a rainbow sheen that is strongest around the outer edge.
/// `e` = 0 deep inside the border → 1 at the die-cut edge.
/// Silver holographic base: brushed silver everywhere, washed with pastel rainbow light
/// (cyan / pink / yellow) across the whole surface, strongest at the edge and in light streaks.
func chrome(_ u: Float, _ v: Float, _ n: SIMD2<Float>, _ e: Float, _ x: Int, _ y: Int) -> SIMD3<Float> {
    let light = SIMD2<Float>(-0.55, -0.83)
    let ndl = (n * light).sum()
    let st = streak(u, v)
    let grad = 0.74 + 0.14 * sin((u * 0.7 + v) * 6.0 + 0.8) + 0.10 * ndl
    let brush = 0.02 * sin((u - v) * 1800) * sin((u - v) * 37)
    let cr = Cr[y * N + x] * 0.035
    let silver = SIMD3<Float>(0.87, 0.88, 0.91) * (grad + brush + cr) + SIMD3<Float>(repeating: st * 0.20)
    let k = premium ? min(0.9, 0.55 + 0.20 * pow(e, 1.2) + 0.25 * st) : min(0.8, 0.30 + 0.25 * pow(e, 1.2) + 0.30 * st)
    let rainbow = foilColor(holoHue(u * 1.6, v * 1.6) + e * 0.2, premium ? 0.80 : 0.50) * (0.95 + 0.12 * ndl + cr)
    var c = silver * (1 - k) + rainbow * k
    c += SIMD3<Float>(repeating: pow(max(0, ndl), 10) * 0.5)
    return c
}
/// Premium foil palette: cyan → emerald → gold → magenta → purple → cyan.
func palette(_ h: Float) -> SIMD3<Float> {
    let stops: [SIMD3<Float>] = [[0.10, 0.85, 0.98], [0.05, 0.80, 0.50], [1.00, 0.80, 0.28], [1.00, 0.18, 0.72], [0.55, 0.25, 0.98]]
    let t = (h - floor(h)) * Float(stops.count), i = Int(t) % stops.count, f = t - floor(t)
    let a = stops[i], b = stops[(i + 1) % stops.count], e = f * f * (3 - 2 * f)
    return a * (1 - e) + b * e
}
func foilColor(_ h: Float, _ sat: Float) -> SIMD3<Float> {
    premium ? (SIMD3<Float>(repeating: 1) * (1 - sat) + palette(h) * sat) : hsv(h, sat, 1)
}
func overlayBlend(_ base: Float, _ top: Float) -> Float { base < 0.5 ? 2 * base * top : 1 - 2 * (1 - base) * (1 - top) }

// glitter
var rng = SystemRandomNumberGenerator()
var Gl = [Float](repeating: 0, count: N * N)
for _ in 0..<(N * N / 2600) { Gl[Int.random(in: 0..<(N * N), using: &rng)] = Float.random(in: 0.5...1, using: &rng) }
Gl = blur(Gl, Nf / 2600).map { min(1, $0 * 8) }

// crinkled foil: random height field (two scales) → lighting from upper-left, normalised to ~±1
var seed: UInt64 = 0x5EC0FFEE
func rnd() -> Float { seed = seed &* 6364136223846793005 &+ 1442695040888963407; return Float(seed >> 40) / Float(1 << 24) }
let noise = (0..<N * N).map { _ in rnd() - 0.5 }
let h1 = blur(noise, Nf / 3200), h2 = blur(noise, Nf / 1300)
var Hh = [Float](repeating: 0, count: N * N)
func std(_ a: [Float]) -> Float { var s: Float = 0; for k in Swift.stride(from: 0, to: a.count, by: 97) { s += a[k] * a[k] }; return (s / Float(a.count / 97)).squareRoot() + 1e-9 }
let s1 = std(h1), s2 = std(h2)
for k in 0..<N * N { Hh[k] = h1[k] / s1 * 0.45 + h2[k] / s2 }
var Cr = [Float](repeating: 0, count: N * N)
let dd = max(1, N / 1024)
for y in dd..<(N - dd) { for x in dd..<(N - dd) { Cr[y * N + x] = (Hh[(y - dd) * N + x - dd] - Hh[(y + dd) * N + x + dd]) } }
let sc = std(Cr); Cr = Cr.map { max(-2, min(2, $0 / sc)) * 0.5 }

// coloured light blobs reflected in the foil (like the references' soft rainbow hot spots)
let blobCount = 16
let blobs: [(x: Float, y: Float, r: Float, c: SIMD3<Float>)] = (0..<blobCount).map { _ in
    (rnd() * Nf, rnd() * Nf, Nf * (0.05 + rnd() * 0.10), foilColor(rnd(), 0.75)) }
let lowN = N / 8
var BL = [SIMD3<Float>](repeating: .zero, count: lowN * lowN)
for y in 0..<lowN { for x in 0..<lowN {
    let fx = Float(x * 8 + 4), fy = Float(y * 8 + 4); var acc = SIMD3<Float>(repeating: 0)
    for bl in blobs { let d2 = ((fx - bl.x) * (fx - bl.x) + (fy - bl.y) * (fy - bl.y)) / (bl.r * bl.r); if d2 < 9 { acc += bl.c * exp(-d2) } }
    BL[y * lowN + x] = simd_min(acc, SIMD3<Float>(repeating: 1)) } }
func blobAt(_ x: Int, _ y: Int) -> SIMD3<Float> {   // bilinear from the 1/8 grid
    let gx = max(0, min(Float(lowN - 1), (Float(x) - 4) / 8)), gy = max(0, min(Float(lowN - 1), (Float(y) - 4) / 8))
    let x0 = Int(gx), y0 = Int(gy), x1 = min(lowN - 1, x0 + 1), y1 = min(lowN - 1, y0 + 1), tx = gx - Float(x0), ty = gy - Float(y0)
    let a = BL[y0 * lowN + x0] * (1 - tx) + BL[y0 * lowN + x1] * tx, b = BL[y1 * lowN + x0] * (1 - tx) + BL[y1 * lowN + x1] * tx
    return a * (1 - ty) + b * ty }

// ---- v4 layers ----
let rimW = b * 0.38                                         // crisp white outer border
let Oin = premium ? threshold(blur(morph(O, radius: rimW, grow: false), rimW * 0.15), 0.5, 10) : O
let Ab = blur(A, Nf / 1800)                                 // raised ink relief
let inkShadow = blur(A, Nf / 700)
var Sc = [Float](repeating: 0, count: premium ? N * N : 1) // micro-scratches
if premium {
    for _ in 0..<(N / 9) {
        var x = rnd() * Nf, y = rnd() * Nf
        let ang = rnd() * .pi, len = Nf * (0.005 + rnd() * rnd() * 0.04), str = 0.2 + rnd() * 0.5
        let dx = cos(ang), dy = sin(ang)
        for _ in 0..<Int(len) { let xi = Int(x), yi = Int(y); if xi >= 0, xi < N, yi >= 0, yi < N { Sc[yi * N + xi] = max(Sc[yi * N + xi], str) }; x += dx; y += dy }
    }
    Sc = blur(Sc, Nf / 4000).map { min(1, $0 * 2.5) }
}
/// Softbox reflection from the upper-left: a big soft rectangle-ish glow on the laminate.
func softbox(_ u: Float, _ v: Float) -> Float {
    let du = (u - 0.30) / 0.22, dv = (v - 0.24) / 0.16
    return exp(-(pow(du * du, 1.6) + pow(dv * dv, 1.6)))
}

/// Front of the sticker at a source pixel (holo border + foiled photo).
func frontColor(_ x: Int, _ y: Int) -> SIMD3<Float> {
    let i = y * N + x
    let u = Float(x) / Nf, v = Float(y) / Nf
    let gx = at(Os, x + 2, y) - at(Os, x - 2, y), gy = at(Os, x, y + 2) - at(Os, x, y - 2)
    let gl = (gx * gx + gy * gy).squareRoot()
    let n = SIMD2<Float>(-gx, -gy) / max(gl, 0.04)   // outward normal, fades to 0 on flat areas (no noise)
    var c = chrome(u, v, n, min(1, max(0, (0.97 - Os[i]) / 0.42)), x, y)
    c += SIMD3<Float>(repeating: Gl[i] * 0.45)
    let a = A[i]
    if a > 0 {
        var p = SIMD3<Float>(Float(photoBuf[i * 4]), Float(photoBuf[i * 4 + 1]), Float(photoBuf[i * 4 + 2])) / 255 / max(rawA[i], 1e-3)
        p = simd_clamp(p, SIMD3<Float>(repeating: 0), SIMD3<Float>(repeating: 1))
        // printed foil: keep the art's colour, add metallic crinkle shading, coloured light hot-spots and a sheen
        let lum = (p * SIMD3<Float>(0.299, 0.587, 0.114)).sum()
        let f = foilColor(holoHue(u, v) + lum * 0.35, 0.65)
        let ov = SIMD3<Float>(overlayBlend(p.x, f.x), overlayBlend(p.y, f.y), overlayBlend(p.z, f.z))
        var q = p * (1 - foil * 0.35) + ov * (foil * 0.35)
        q *= (0.88 + Cr[i] * 0.09 * foil + 0.10 * streak(u, v))               // crinkled metal
        let hot = blobAt(x, y) * (0.55 * foil)
        q = 1 - (1 - q) * (1 - hot)                                             // light blobs (screen)
        let sh = streak(u, v) * 0.18 + Gl[i] * 0.18
        q = 1 - (1 - q) * (1 - f * sh)
        if silverWhite {                                                        // white ink → silver holo
            let mx = max(p.x, max(p.y, p.z)), mn = min(p.x, min(p.y, p.z))
            let w = min(1, max(0, (lum - 0.72) / 0.18)) * min(1, max(0, (0.25 - (mx - mn)) / 0.15))
            if w > 0 { q = q * (1 - w) + chrome(u * 1.3, v * 1.3, SIMD2<Float>(0, 0), 0.3, x, y) * w }
        }
        // tiny inner keyline where the art meets the border (printed edge)
        let edge = max(0, 1 - abs(As[i] - 0.5) * 6) * (premium ? 0.08 : 0.18)
        q *= (1 - edge)
        if premium {   // slightly raised printed ink: lit on the upper-left lip, shaded on the lower-right
            let o = max(1, N / 1400)
            let relief = (at(Ab, x - o, y - o) - at(Ab, x + o, y + o)) * 1.4
            q += SIMD3<Float>(repeating: relief * 0.35)
        }
        c = c * (1 - a) + q * a
    }
    if premium {
        // ink casts a hair of shadow onto the foil (down-right)
        let o2 = max(1, N / 900)
        let isd = at(inkShadow, x - o2, y - o2) * (1 - a) * 0.28
        c *= (1 - isd)
        if hologram {
            // diffraction grating: very fine rainbow lines whose colour sweeps across the sticker
            let ang: Float = 0.42, d = u * cos(ang) + v * sin(ang)
            let warp = 0.0035 * sin(u * 23 + v * 17)
            let g = pow(0.5 + 0.5 * sin((d + warp) * 190 * 2 * .pi), 6)
            let gcol = palette(d * 7 + v * 1.5)
            // pressed star motif on a staggered grid, each star a different colour
            let tile: Float = 1 / 19
            let row = floor(v / tile), sx = u / tile + (Int(row) % 2 == 0 ? 0 : 0.5)
            let lx = sx - floor(sx) - 0.5, ly = v / tile - row - 0.5
            let r = (lx * lx + ly * ly).squareRoot(), th = atan2(ly, lx) + .pi / 2
            let rs = 0.22 * (0.66 + 0.34 * cos(5 * th))
            let line = max(0, 1 - abs(r - rs) / 0.045) + max(0, 1 - r / 0.05) * 0.8   // outline + bright centre dot
            let scol = palette(floor(sx) * 0.17 + row * 0.11 + d * 3)
            let light = 0.35 + streak(u, v) + 0.8 * softbox(u, v)
            let k = light * (a > 0.5 ? 0.24 : 0.75) * Oin[i]
            let add = (gcol * g * 0.45 + scol * line * 0.85) * k
            c = 1 - (1 - simd_clamp(c, .zero, SIMD3<Float>(repeating: 1))) * (1 - simd_clamp(add, .zero, SIMD3<Float>(repeating: 1)))
        }
        // crisp white vinyl border at the die-cut edge
        let rm = max(0, O[i] - Oin[i])
        if rm > 0 {
            let white = SIMD3<Float>(0.955, 0.955, 0.95) * (0.93 + 0.10 * (n * SIMD2<Float>(-0.55, -0.83)).sum())
            c = c * (1 - rm) + white * rm
        }
        // laminate: softbox reflection, micro-scratches that catch the light, rim light from the right
        let sb = softbox(u, v)
        c = c * (1 - sb * 0.10) + SIMD3<Float>(repeating: sb * 0.22)
        c += SIMD3<Float>(repeating: Sc[i] * (0.05 + 0.35 * sb + 0.15 * streak(u, v)))
        let rimBand = max(0, 1 - abs(Os[i] - 0.55) * 4)
        c += SIMD3<Float>(0.9, 0.95, 1.0) * pow(max(0, n.x), 2.5) * rimBand * 0.55
    }
    // bevel on the die-cut edge (vinyl thickness), light from upper-left
    let bev = (at(Os, x - 3, y - 3) - at(Os, x + 3, y + 3)) * 1.6
    c += SIMD3<Float>(repeating: bev * 0.35)
    // clear-coat gloss sweep
    let gloss = pow(max(0, sin((u + v) * .pi * 1.05 - 0.55)), 30) * 0.20
    c += SIMD3<Float>(repeating: gloss)
    return c
}

/// Back side of the vinyl: brushed silver with a faint rainbow.
func backColor(_ x: Int, _ y: Int, shade: Float) -> SIMD3<Float> {
    let u = Float(x) / Nf, v = Float(y) / Nf
    if premium {   // matte adhesive: warm light grey, fine grain, no rainbow; white vinyl layer shows at the edge
        let grain = Cr[min(N * N - 1, max(0, y * N + x))] * 0.025
        var m = SIMD3<Float>(0.74, 0.73, 0.70) * (0.50 + 0.40 * min(1, shade)) + SIMD3<Float>(repeating: grain)
        let rm = max(0, at(O, x, y) - at(Oin, x, y))
        m = m * (1 - rm) + SIMD3<Float>(repeating: 0.97 * (0.6 + 0.4 * shade)) * rm
        return m
    }
    let tint = hsv(holoHue(v * 2, u * 2) + 0.3, 0.50, 1)
    let base = SIMD3<Float>(0.88, 0.85, 0.80) * 0.6 + tint * 0.4
    let brushed = 0.03 * sin(Float(x) * 1.7 + Float(y) * 0.2)
    return base * shade + SIMD3<Float>(repeating: brushed)
}

// ---------- shadows ----------
// Body shadow excludes the lifted part (it is drawn by the curl shadow below).
var body = [Float](repeating: 0, count: N * N)
var lifted = [Float](repeating: 0, count: N * N)    // footprint of the curl projected on the surface
for y in 0..<N { for x in 0..<N {
    let i = y * N + x, s = sOf(Float(x), Float(y))
    body[i] = s > pt ? 0 : O[i]
    if s <= pt + pr, s >= pt - (pL - .pi * pr) {
        let u = s >= pt ? pr * (.pi - asin(min(1, (s - pt) / pr))) : .pi * pr + (pt - s)
        let sx = Float(x) + (pt + u - s) * pdx, sy = Float(y) + (pt + u - s) * pdy
        lifted[i] = at(O, Int(sx.rounded()), Int(sy.rounded()))
    }
} }
let shadowSoft = blur(body, Nf * 0.018)
let shadowTight = blur(body, Nf * 0.004)
let curlShadow = blur(lifted, Nf * 0.010)

// ---------- composite ----------
var out = [UInt8](repeating: 0, count: N * N * 4)
for y in 0..<N {
    for x in 0..<N {
        let i = y * N + x
        let fx = Float(x), fy = Float(y)
        // charcoal backdrop with a gentle vignette
        let dd = hypot(fx - Nf * 0.5, fy - Nf * 0.48) / Nf
        var c = premium
            ? SIMD3<Float>(repeating: 0.030 + 0.030 * exp(-pow(hypot(fx / Nf - 0.25, fy / Nf - 0.2) / 0.45, 2)) - dd * 0.012)   // deep matte black, softbox spill
            : SIMD3<Float>(repeating: 0.085 - dd * 0.05)
        // contact + soft drop shadows (down-right)
        let sh = max(at(shadowSoft, x - N / 110, y - N / 70) * 0.75, at(shadowTight, x - N / 600, y - N / 400) * 0.9)
        c *= (1 - sh)
        let s = sOf(fx, fy)
        if premium {   // visible vinyl thickness: the side wall peeks out down-right of the flat sticker
            let t = max(2, N / 650)
            let wall = at(body, x - t, y - t) * (1 - body[i])
            if wall > 0 {
                let nx = Float(at(body, x - t - 2, y - t) - at(body, x - t + 2, y - t))
                let wc = SIMD3<Float>(repeating: 0.42 + 0.25 * max(0, -nx)) + SIMD3<Float>(0.15, 0.17, 0.2) * max(0, nx) // rim light on the right
                c = c * (1 - wall) + wc * wall
            }
        }

        // flat sticker (not lifted)
        let fa = body[i]
        if fa > 0 { c = c * (1 - fa) + frontColor(x, y) * fa }

        // curl shadow falls on the sticker and floor, offset away from the light
        let cs = at(curlShadow, x - N / 160, y + N / 160) * 0.8
        c *= (1 - cs * (1 - lifted[i] * 0.0))

        // the rolled flap (draw the highest layer that exists at this pixel)
        if s <= pt + pr, s >= pt - (pL - .pi * pr) {
            var drawn = false
            // candidates from top to bottom: flat back part (h = 2r), upper cylinder (back), lower cylinder (front)
            var cands: [(u: Float, back: Bool, theta: Float)] = []
            if s <= pt { cands.append((.pi * pr + (pt - s), true, .pi)) }
            if s >= pt {
                let th = asin(min(1, (s - pt) / pr))
                cands.append((pr * (.pi - th), true, .pi - th))
                cands.append((pr * th, false, th))
            }
            for cand in cands where cand.u <= pL && !drawn {
                let off = pt + cand.u - s
                let sx = fx + off * pdx, sy = fy + off * pdy
                let ix = Int(sx.rounded()), iy = Int(sy.rounded())
                let m = at(O, ix, iy)
                guard m > 0.02 else { continue }
                // cylinder lighting: normal tilts with θ; bright band near the top of the roll
                let th = cand.theta
                let lightAlong = -cos(th) * 0.5 + 0.5        // 0 at the crease side, 1 at the top/back
                var col: SIMD3<Float>
                if cand.back {
                    let shade: Float = th >= .pi - 1e-3 ? 0.95 : 0.35 + 0.55 * pow(sin(th), 0.8) + 0.45 * exp(-pow((th - 2.3) / 0.18, 2))
                    col = backColor(ix, iy, shade: shade)
                    if th >= .pi - 1e-3 {   // flat back: falls off toward the tip, bright near the roll
                        let tipD = (cand.u - .pi * pr) / max(1, pL - .pi * pr)
                        col *= (1.02 - 0.18 * tipD)
                        col += SIMD3<Float>(repeating: max(0, 0.22 - (pt - s) / pr * 0.12) * (premium ? 0.3 : 1))   // highlight on the roll crest
                    }
                } else {
                    col = frontColor(min(N - 1, max(0, ix)), min(N - 1, max(0, iy))) * (0.55 + 0.45 * cos(th))
                }
                col += SIMD3<Float>(repeating: pow(lightAlong, 24) * (premium ? 0.06 : 0.25))
                // thin dark line on the roll's outer edge for definition
                c = c * (1 - m) + col * m
                drawn = true
            }
        }

        let o = simd_clamp(c, SIMD3<Float>(repeating: 0), SIMD3<Float>(repeating: 1)) * 255
        out[i * 4] = UInt8(o.x); out[i * 4 + 1] = UInt8(o.y); out[i * 4 + 2] = UInt8(o.z); out[i * 4 + 3] = 255
    }
}

let octx = CGContext(data: &out, width: N, height: N, bitsPerComponent: 8, bytesPerRow: N * 4, space: rgb,
                     bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
let final = octx.makeImage()!
func save(_ img: CGImage, _ path: String, _ type: CFString, _ props: [CFString: Any] = [:]) {
    let dest = CGImageDestinationCreateWithURL(URL(fileURLWithPath: path) as CFURL, type, 1, nil)!
    CGImageDestinationAddImage(dest, img, props as CFDictionary); CGImageDestinationFinalize(dest)
}
save(final, pos[1], "public.jpeg" as CFString, [kCGImageDestinationLossyCompressionQuality: 0.93])
let pctx = CGContext(data: nil, width: 1024, height: 1024, bitsPerComponent: 8, bytesPerRow: 0, space: rgb,
                     bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
pctx.interpolationQuality = .high; pctx.draw(final, in: CGRect(x: 0, y: 0, width: 1024, height: 1024))
save(pctx.makeImage()!, pos[2], "public.png" as CFString)
print("done", N)
