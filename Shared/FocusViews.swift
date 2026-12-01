import SwiftUI
import SeukkuKit

/// Focus timer colours (MTA rulebook: one red, on black for the running faces).
enum FocusPalette {
    static let red = Color(hex: "FF0000")
    static let face = Color(hex: "F5F5F5")
    static let ink = Color(hex: "000000")
}

extension Font {
    /// Timer numbers: SF Pro Bold, the shipping face behind Figma's Inter Bold stand-in (CLAUDE.md fonts).
    static func focusNumber(_ size: CGFloat) -> Font { .system(size: size, weight: .bold) }
}
