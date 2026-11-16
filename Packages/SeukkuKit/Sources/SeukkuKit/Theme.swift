import SwiftUI

/// Design tokens — mirrors the "Seukku Tokens" variable collection in Figma.
public enum Theme {
    public static let paper = Color(hex: "FFF8EE")
    public static let studioBackground = Color(hex: "F4F1EC")
    public static let surface = Color.white
    public static let ink = Color(hex: "2B2622")
    public static let inkMuted = Color(hex: "6F6760") // 5:1 on studio background (guide §6)
    public static let line = Color(hex: "EADFD2")
    public static let accentPink = Color(hex: "FF8FAB")
    public static let butter = Color(hex: "FFE08A")
    public static let mint = Color(hex: "A8E6CF")
    public static let sky = Color(hex: "A0C4FF")
    public static let lilac = Color(hex: "CDB4FF")
    public static let snapBlue = Color(hex: "618CF2")

    public enum Radius {
        public static let sm: CGFloat = 10
        public static let md: CGFloat = 16
        public static let lg: CGFloat = 24
    }

    public enum Space {
        public static let s4: CGFloat = 4
        public static let s8: CGFloat = 8
        public static let s12: CGFloat = 12
        public static let s16: CGFloat = 16
        public static let s24: CGFloat = 24
        public static let s32: CGFloat = 32
        public static let s48: CGFloat = 48
        public static let s64: CGFloat = 64
    }

    /// Palette lookup for stored tint names (`CanvasLayer` stores names, not colors).
    public static func tint(_ name: String) -> Color {
        switch name {
        case "butter": butter
        case "pink": accentPink
        case "sky": sky
        case "lilac": lilac
        case "mint": mint
        case "snapBlue": snapBlue
        default: Color(hex: name)
        }
    }

    /// The lilac → pink gradient used by the "Exam Countdown" template and widget previews.
    public static let examGradient = LinearGradient(colors: [Color(hex: "A894DB"), Color(hex: "F7ADBF")], startPoint: .top, endPoint: .bottom)
}

public extension Font {
    /// Handwritten face for words and titles (Gaegu Bold). Falls back to the system rounded face
    /// if the font file is not bundled yet.
    static func handwritten(_ size: CGFloat) -> Font {
        if UIFont(name: "Gaegu-Bold", size: size) != nil { return .custom("Gaegu-Bold", size: size) }
        return .system(size: size * 0.85, weight: .semibold, design: .rounded)
    }

    /// Big numbers: clock, countdown (Figma uses Nunito Black as a stand-in for SF Rounded Black).
    static func numeral(_ size: CGFloat) -> Font { .system(size: size, weight: .black, design: .rounded) }
}

public extension Color {
    init(hex: String) {
        var v: UInt64 = 0
        Scanner(string: hex.trimmingCharacters(in: CharacterSet(charactersIn: "#"))).scanHexInt64(&v)
        self.init(.sRGB, red: Double((v >> 16) & 0xFF) / 255, green: Double((v >> 8) & 0xFF) / 255, blue: Double(v & 0xFF) / 255)
    }
}
