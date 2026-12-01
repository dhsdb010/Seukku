import Foundation
import CoreGraphics

/// The built-in die-cut sticker shapes (mirrors the `Sticker/*` components in Figma).
public enum StarterSticker: String, Codable, CaseIterable, Sendable {
    case star, heart, cloud, mug

    /// Bounds of the drawn shape inside its 100×100 design space, as a unit rect (0...1).
    /// Used to fit the selection box to the visible sticker instead of its square frame.
    public var visibleBounds: CGRect {
        switch self {
        case .star: CGRect(x: 0.05, y: 0.06, width: 0.90, height: 0.85)
        case .heart: CGRect(x: 0.06, y: 0.08, width: 0.88, height: 0.80)
        case .cloud: CGRect(x: 0.06, y: 0.14, width: 0.90, height: 0.64)
        case .mug: CGRect(x: 0.20, y: 0.36, width: 0.64, height: 0.52)
        }
    }

    /// Palette name (see `Theme.tint(_:)`) each starter sticker uses by default.
    public var defaultTintName: String {
        switch self {
        case .star: "butter"
        case .heart: "pink"
        case .cloud: "sky"
        case .mug: "lilac"
        }
    }
}

public enum LayerKind: Codable, Hashable, Sendable {
    /// A starter sticker shape, tinted with a palette color name.
    case starter(StarterSticker, tint: String)
    /// A collected sticker PNG stored in the App Group (`Stickers/<id>.png`).
    case collected(stickerID: UUID)
    /// A photo frame. `assetName` is nil until the user fills the placeholder.
    case photo(assetName: String?, caption: String)
    /// A handwritten word / quote sticker.
    case word(String)
    /// A washi-tape strip.
    case tape(tint: String)

    /// Human-readable name for the Layers list and VoiceOver.
    public var displayName: String {
        switch self {
        case .starter(let k, _): "\(k.rawValue.capitalized) sticker"
        case .collected: "Daily Snap sticker"
        case .word(let t): "“\(t)”"
        case .tape: "Washi tape"
        case .photo(_, let c): "Photo · \(c)"
        }
    }
}

/// One item on the Lock Screen Studio canvas.
/// Positions are normalized (0...1) against the canvas so a design renders at any device size.
public struct CanvasLayer: Codable, Hashable, Sendable, Identifiable {
    public var id: UUID
    public var kind: LayerKind
    public var center: CGPoint
    /// Base width as a fraction of the canvas width.
    public var width: CGFloat
    public var scale: CGFloat
    public var rotationDegrees: Double

    public init(id: UUID = UUID(), kind: LayerKind, center: CGPoint, width: CGFloat, scale: CGFloat = 1, rotationDegrees: Double = 0) {
        self.id = id
        self.kind = kind
        self.center = center
        self.width = width
        self.scale = scale
        self.rotationDegrees = rotationDegrees
    }

    /// Approximate normalized bounding rect (ignores rotation), used for safe-zone checks.
    public func normalizedFrame(aspectRatio: CGFloat = 1, canvasAspect: CGFloat = SafeZones.referenceSize.width / SafeZones.referenceSize.height) -> CGRect {
        let w = width * scale
        let h = w / aspectRatio * canvasAspect
        return CGRect(x: center.x - w / 2, y: center.y - h / 2, width: w, height: h)
    }
}

/// A full Lock Screen design. Layers are stored back-to-front.
public struct Board: Codable, Hashable, Sendable, Identifiable {
    public var id: UUID
    public var name: String
    public var templateID: String
    public var layers: [CanvasLayer]

    public init(id: UUID = UUID(), name: String, templateID: String, layers: [CanvasLayer]) {
        self.id = id
        self.name = name
        self.templateID = templateID
        self.layers = layers
    }

    public mutating func bringToFront(_ id: UUID) {
        guard let i = layers.firstIndex(where: { $0.id == id }) else { return }
        layers.append(layers.remove(at: i))
    }
}
